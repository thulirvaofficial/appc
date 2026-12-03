import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/api_endpoints.dart';
import '../core/network/api_client.dart';
import 'api_provider.dart';

class RewardsState {
  final bool isLoading;
  final String? error;
  final Map<String, dynamic> wallet;
  final Map<String, dynamic> loyalty;
  final Map<String, dynamic> cashback;
  final Map<String, dynamic> deposits;
  final Map<String, dynamic> configs;

  const RewardsState({
    this.isLoading = false,
    this.error,
    this.wallet = const {},
    this.loyalty = const {},
    this.cashback = const {},
    this.deposits = const {},
    this.configs = const {},
  });

  double get walletBalance => ((wallet['available_balance'] ?? 0) as num).toDouble();
  int get loyaltyPoints => ((loyalty['available_points'] ?? 0) as num).toInt();
  double get loyaltyValueInr => ((loyalty['point_value_inr'] ?? 0) as num).toDouble();
  double get availableCashback => ((cashback['available_cashback'] ?? 0) as num).toDouble();
  double get eligibleDepositRewards => ((deposits['eligible_rewards'] ?? 0) as num).toDouble();

  RewardsState copyWith({
    bool? isLoading,
    String? error,
    Map<String, dynamic>? wallet,
    Map<String, dynamic>? loyalty,
    Map<String, dynamic>? cashback,
    Map<String, dynamic>? deposits,
    Map<String, dynamic>? configs,
  }) {
    return RewardsState(
      isLoading: isLoading ?? this.isLoading,
      error: error,
      wallet: wallet ?? this.wallet,
      loyalty: loyalty ?? this.loyalty,
      cashback: cashback ?? this.cashback,
      deposits: deposits ?? this.deposits,
      configs: configs ?? this.configs,
    );
  }
}

class RewardsNotifier extends StateNotifier<RewardsState> {
  final ApiClient _api;

  RewardsNotifier(this._api) : super(const RewardsState());

  Future<void> fetchSummary() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final res = await _api.get(ApiEndpoints.rewardsSummary);
      final data = res.data;
      if (data is Map && data['success'] == true) {
        state = state.copyWith(
          isLoading: false,
          wallet: Map<String, dynamic>.from(data['wallet'] ?? {}),
          loyalty: Map<String, dynamic>.from(data['loyalty'] ?? {}),
          cashback: Map<String, dynamic>.from(data['cashback'] ?? {}),
          deposits: Map<String, dynamic>.from(data['deposits'] ?? {}),
          configs: Map<String, dynamic>.from(data['configs'] ?? {}),
        );
      } else {
        state = state.copyWith(isLoading: false, error: 'Failed to load rewards');
      }
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<Map<String, dynamic>> previewLoyaltyRedeem(int points, {double? orderTotal}) async {
    final res = await _api.post(
      ApiEndpoints.loyaltyPreviewRedeem,
      data: {'points': points, if (orderTotal != null) 'order_total': orderTotal},
    );
    return Map<String, dynamic>.from(res.data ?? {});
  }

  Future<bool> redeemPointsToWallet(int points) async {
    final res = await _api.post(ApiEndpoints.loyaltyRedeem, data: {'points': points});
    final data = res.data;
    if (data is Map && data['success'] == true) {
      state = state.copyWith(
        wallet: Map<String, dynamic>.from(data['wallet'] ?? state.wallet),
        loyalty: Map<String, dynamic>.from(data['loyalty'] ?? state.loyalty),
      );
      return true;
    }
    return false;
  }

  Future<bool> claimCashback() async {
    final res = await _api.post(ApiEndpoints.cashbackClaim, data: {});
    final data = res.data;
    if (data is Map && data['success'] == true) {
      state = state.copyWith(
        wallet: Map<String, dynamic>.from(data['wallet'] ?? state.wallet),
        cashback: Map<String, dynamic>.from(data['cashback'] ?? state.cashback),
      );
      return true;
    }
    return false;
  }

  Future<bool> claimDepositReward(dynamic depositId) async {
    final res = await _api.post('${ApiEndpoints.deposits}/$depositId/claim', data: {});
    final data = res.data;
    if (data is Map && data['success'] == true) {
      state = state.copyWith(
        wallet: Map<String, dynamic>.from(data['wallet'] ?? state.wallet),
        deposits: Map<String, dynamic>.from(data['deposits'] ?? state.deposits),
      );
      return true;
    }
    return false;
  }
}

final rewardsProvider = StateNotifierProvider<RewardsNotifier, RewardsState>((ref) {
  return RewardsNotifier(ref.watch(apiClientProvider));
});

