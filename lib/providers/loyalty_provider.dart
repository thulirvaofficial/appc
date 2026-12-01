import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/api_endpoints.dart';
import '../core/network/api_client.dart';
import 'api_provider.dart';

class LoyaltyState {
  final int availablePoints;
  final int lifetimeEarned;
  final int lifetimeRedeemed;
  final double storeCreditBalance;
  final List<Map<String, dynamic>> transactions;
  final List<Map<String, dynamic>> rewards;
  final List<Map<String, dynamic>> redemptions;
  final List<Map<String, dynamic>> potDeposits;
  final bool isLoading;
  final String? error;

  const LoyaltyState({
    this.availablePoints = 0,
    this.lifetimeEarned = 0,
    this.lifetimeRedeemed = 0,
    this.storeCreditBalance = 0.0,
    this.transactions = const [],
    this.rewards = const [],
    this.redemptions = const [],
    this.potDeposits = const [],
    this.isLoading = false,
    this.error,
  });

  LoyaltyState copyWith({
    int? availablePoints,
    int? lifetimeEarned,
    int? lifetimeRedeemed,
    double? storeCreditBalance,
    List<Map<String, dynamic>>? transactions,
    List<Map<String, dynamic>>? rewards,
    List<Map<String, dynamic>>? redemptions,
    List<Map<String, dynamic>>? potDeposits,
    bool? isLoading,
    String? error,
  }) {
    return LoyaltyState(
      availablePoints: availablePoints ?? this.availablePoints,
      lifetimeEarned: lifetimeEarned ?? this.lifetimeEarned,
      lifetimeRedeemed: lifetimeRedeemed ?? this.lifetimeRedeemed,
      storeCreditBalance: storeCreditBalance ?? this.storeCreditBalance,
      transactions: transactions ?? this.transactions,
      rewards: rewards ?? this.rewards,
      redemptions: redemptions ?? this.redemptions,
      potDeposits: potDeposits ?? this.potDeposits,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

final loyaltyProvider = StateNotifierProvider<LoyaltyNotifier, LoyaltyState>((ref) {
  return LoyaltyNotifier(ref.watch(apiClientProvider));
});

class LoyaltyNotifier extends StateNotifier<LoyaltyState> {
  final ApiClient _api;
  LoyaltyNotifier(this._api) : super(const LoyaltyState());

  void reset() {
    state = const LoyaltyState();
  }

  Future<void> loadAll() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final results = await Future.wait([
        _api.dio.get(ApiEndpoints.loyaltySummary),
        _api.dio.get(ApiEndpoints.rewards),
        _api.dio.get(ApiEndpoints.myCurdPots),
      ]);
      final sumData = results[0].data as Map<String, dynamic>? ?? {};
      final rwdData = results[1].data as Map<String, dynamic>? ?? {};
      final potData = results[2].data as Map<String, dynamic>? ?? {};

      final acc = sumData['account'] as Map<String, dynamic>? ?? {};
      state = state.copyWith(
        availablePoints: int.tryParse((acc['available_points'] ?? 0).toString()) ?? 0,
        lifetimeEarned: int.tryParse((acc['lifetime_earned'] ?? 0).toString()) ?? 0,
        lifetimeRedeemed: int.tryParse((acc['lifetime_redeemed'] ?? 0).toString()) ?? 0,
        storeCreditBalance: double.tryParse((acc['store_credit_balance'] ?? 0).toString()) ?? 0.0,
        transactions: List<Map<String, dynamic>>.from((sumData['transactions'] as List?) ?? const []),
        redemptions: List<Map<String, dynamic>>.from((sumData['redemptions'] as List?) ?? const []),
        rewards: List<Map<String, dynamic>>.from((rwdData['rewards'] as List?) ?? const []),
        potDeposits: List<Map<String, dynamic>>.from((potData['deposits'] as List?) ?? const []),
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Could not load loyalty & rewards');
    }
  }

  Future<String?> redeemReward(String rewardId) async {
    try {
      final res = await _api.dio.post(
        ApiEndpoints.redeemReward,
        data: {'reward_id': rewardId, 'idempotency_key': 'app_${rewardId}_${DateTime.now().millisecondsSinceEpoch}'},
      );
      if (res.data?['success'] == true) {
        await loadAll();
        return null;
      }
      return res.data?['message']?.toString() ?? 'Failed to redeem reward';
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> requestPotReturn(String depositId) async {
    try {
      final res = await _api.dio.post('${ApiEndpoints.curdPotsBase}/$depositId/request-return');
      if (res.data?['success'] == true) {
        await loadAll();
        return null;
      }
      return res.data?['message']?.toString() ?? 'Failed to request return';
    } catch (e) {
      return e.toString();
    }
  }
}

