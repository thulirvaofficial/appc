import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/api_endpoints.dart';
import '../data/models/coupon_model.dart';
import 'api_provider.dart';
import 'service_provider.dart';

class CouponState {
  final List<CouponModel> coupons;
  final bool isLoading;
  final String? errorMessage;

  CouponState({
    this.coupons = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  CouponState copyWith({
    List<CouponModel>? coupons,
    bool? isLoading,
    String? errorMessage,
  }) {
    return CouponState(
      coupons: coupons ?? this.coupons,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

class CouponNotifier extends StateNotifier<CouponState> {
  final Ref ref;
  int _reqSeq = 0;

  CouponNotifier(this.ref) : super(CouponState()) {
    ref.listen<ThulirvaService>(activeServiceProvider, (prev, next) {
      if (prev != next) {
        state = CouponState(isLoading: true);
        fetchCoupons();
      }
    });
    fetchCoupons();
  }

  void resetState() {
    state = CouponState();
  }

  Future<void> fetchCoupons() async {
    final reqId = ++_reqSeq;
    final svc = ref.read(activeServiceProvider).apiValue;
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final api = ref.read(apiClientProvider);
      final res = await api
          .get(ApiEndpoints.coupons, queryParameters: {'service_type': svc})
          .timeout(const Duration(seconds: 10));
      if (reqId != _reqSeq || ref.read(activeServiceProvider).apiValue != svc) return;
      final data = res.data;

      if (data is Map && data['success'] == true && data['coupons'] != null) {
        final list = (data['coupons'] as List)
            .map((c) => CouponModel.fromJson(c as Map<String, dynamic>))
            .where((c) => c.status == 'active')
            .toList();
        state = state.copyWith(coupons: list, isLoading: false, errorMessage: null);
      } else {
        state = state.copyWith(coupons: const [], isLoading: false, errorMessage: 'No active coupons available');
      }
    } catch (e) {
      if (reqId != _reqSeq || ref.read(activeServiceProvider).apiValue != svc) return;
      state = state.copyWith(coupons: const [], isLoading: false, errorMessage: 'Failed to connect. Please check network and retry.');
    }
  }
}

final couponProvider = StateNotifierProvider<CouponNotifier, CouponState>((ref) {
  return CouponNotifier(ref);
});
