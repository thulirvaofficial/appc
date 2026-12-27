import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/api_endpoints.dart';
import '../core/storage/storage_service.dart';
import '../data/models/cart_item_model.dart';
import '../data/models/product_model.dart';
import 'api_provider.dart';
import 'business_config_provider.dart';
import 'service_provider.dart';
import 'settings_provider.dart';

class CartState {
  final List<CartItemModel> items;
  final double discountAmount;
  final String? appliedCouponCode;
  final String? couponMessage;
  final bool isApplyingCoupon;
  final bool isPickupOnly;
  final double fixedDeliveryCharge;
  final double freeDeliveryThreshold;
  final bool deliveryChargesEnabled;
  final double tipAmount;
  final bool isCustomTip;

  CartState({
    this.items = const [],
    this.discountAmount = 0.0,
    this.appliedCouponCode,
    this.couponMessage,
    this.isApplyingCoupon = false,
    this.isPickupOnly = false,
    this.fixedDeliveryCharge = 40.0,
    this.freeDeliveryThreshold = 500.0,
    this.deliveryChargesEnabled = true,
    this.tipAmount = 0.0,
    this.isCustomTip = false,
  });

  int get totalItemCount => items.fold(0, (sum, i) => sum + i.quantity);

  double get subtotal => items.fold(0.0, (sum, i) => sum + i.totalPrice);

  double get deliveryCharge {
    if (isPickupOnly) return 0.0;
    if (!deliveryChargesEnabled) return 0.0;
    if (subtotal == 0.0) return 0.0;
    return (subtotal >= freeDeliveryThreshold) ? 0.0 : fixedDeliveryCharge;
  }

  double get grandTotal {
    final raw = subtotal - discountAmount + deliveryCharge + tipAmount;
    return raw > 0.0 ? raw : 0.0;
  }

  CartState copyWith({
    List<CartItemModel>? items,
    double? discountAmount,
    String? appliedCouponCode,
    String? couponMessage,
    bool clearCoupon = false,
    bool? isApplyingCoupon,
    bool? isPickupOnly,
    double? fixedDeliveryCharge,
    double? freeDeliveryThreshold,
    bool? deliveryChargesEnabled,
    double? tipAmount,
    bool? isCustomTip,
  }) {
    return CartState(
      items: items ?? this.items,
      discountAmount: clearCoupon ? 0.0 : (discountAmount ?? this.discountAmount),
      appliedCouponCode: clearCoupon ? null : (appliedCouponCode ?? this.appliedCouponCode),
      couponMessage: clearCoupon ? null : (couponMessage ?? this.couponMessage),
      isApplyingCoupon: isApplyingCoupon ?? this.isApplyingCoupon,
      isPickupOnly: isPickupOnly ?? this.isPickupOnly,
      fixedDeliveryCharge: fixedDeliveryCharge ?? this.fixedDeliveryCharge,
      freeDeliveryThreshold: freeDeliveryThreshold ?? this.freeDeliveryThreshold,
      deliveryChargesEnabled: deliveryChargesEnabled ?? this.deliveryChargesEnabled,
      tipAmount: tipAmount ?? this.tipAmount,
      isCustomTip: isCustomTip ?? this.isCustomTip,
    );
  }
}

class CartNotifier extends StateNotifier<CartState> {
  final Ref ref;
  bool _isCouponOpInProgress = false;
  bool _isRevalidating = false;

  CartNotifier(this.ref) : super(CartState()) {
    final biz = ref.read(businessConfigProvider);
    state = state.copyWith(
      fixedDeliveryCharge: biz.fixedDeliveryCharge,
      freeDeliveryThreshold: biz.freeDeliveryThreshold,
      deliveryChargesEnabled: biz.deliveryChargesEnabled,
    );
    _loadCart();

    // Listen to business configuration updates
    ref.listen<BusinessConfigState>(businessConfigProvider, (prev, next) {
      if (next.fixedDeliveryCharge != state.fixedDeliveryCharge ||
          next.freeDeliveryThreshold != state.freeDeliveryThreshold ||
          next.deliveryChargesEnabled != state.deliveryChargesEnabled) {
        state = state.copyWith(
          fixedDeliveryCharge: next.fixedDeliveryCharge,
          freeDeliveryThreshold: next.freeDeliveryThreshold,
          deliveryChargesEnabled: next.deliveryChargesEnabled,
        );
      }
    });

    // Listen to store settings pickup mode
    ref.listen<StoreSettingsState>(settingsProvider, (prev, next) {
      if (next.isPickupOnly != state.isPickupOnly) {
        state = state.copyWith(isPickupOnly: next.isPickupOnly);
      }
    });

    // Listen to active service switch (Daily Essentials vs Meat & Seafood)
    ref.listen<ThulirvaService>(activeServiceProvider, (prev, next) {
      if (prev != next) {
        _isCouponOpInProgress = false;
        _isRevalidating = false;
        state = state.copyWith(clearCoupon: true, isApplyingCoupon: false, tipAmount: 0.0, isCustomTip: false);
        _loadCart();
      }
    });
  }

  /// Persisted item count for either service (used for dual-pill badges)
  int getCartCountForService(ThulirvaService svc) {
    final active = ref.read(activeServiceProvider);
    if (svc == active) return state.totalItemCount;
    final uid = _getCurrentUserId() ?? 'guest';
    final saved = StorageService.getCart(userId: '${uid}_${svc.apiValue}');
    int total = 0;
    for (final e in saved) {
      if (e is Map) total += int.tryParse((e['quantity'] ?? 1).toString()) ?? 1;
    }
    return total;
  }

  String _scopedCartKey(String? userId) {
    final svc = ref.read(activeServiceProvider).apiValue;
    final uid = userId ?? _getCurrentUserId() ?? 'guest';
    return '${uid}_$svc';
  }

  String? _getCurrentUserId() {
    final user = StorageService.getUser();
    return user?['id']?.toString();
  }

  void _loadCart({String? userId}) {
    final scopedUid = _scopedCartKey(userId);
    var saved = StorageService.getCart(userId: scopedUid);
    // Migrate legacy un-scoped cart into daily_essentials once
    if (saved.isEmpty && ref.read(activeServiceProvider) == ThulirvaService.dailyEssentials) {
      final legacy = StorageService.getCart(userId: userId ?? _getCurrentUserId());
      if (legacy.isNotEmpty) {
        saved = legacy;
        StorageService.saveCart(legacy.map((e) => Map<String, dynamic>.from(e as Map)).toList(), userId: scopedUid);
      }
    }
    if (saved.isNotEmpty) {
      try {
        final activeSvc = ref.read(activeServiceProvider).apiValue;
        final list = saved
            .map((e) => CartItemModel.fromJson(Map<String, dynamic>.from(e as Map)))
            .where((item) => item.product.serviceType.toLowerCase() == activeSvc)
            .toList();
        state = state.copyWith(items: list);
        return;
      } catch (_) {}
    }
    state = state.copyWith(items: []);
  }

  void _saveCart() {
    StorageService.saveCart(state.items.map((i) => i.toJson()).toList(), userId: _scopedCartKey(null));
  }

  void loadUserCart(String? userId) {
    _loadCart(userId: userId);
  }

  void clearCart() {
    StorageService.deleteCart(userId: _scopedCartKey(null));
    state = state.copyWith(
      items: const [],
      clearCoupon: true,
      discountAmount: 0.0,
      tipAmount: 0.0,
      isCustomTip: false,
    );
  }

  void resetState() {
    clearCart();
  }

  int getProductQuantity(dynamic productId) {
    final targetId = productId.toString();
    for (final item in state.items) {
      if (item.product.id.toString() == targetId) {
        return item.quantity;
      }
    }
    return 0;
  }

  void addToCart(ProductModel product, {int quantity = 1, String? variant, ProductVariantModel? variantModel}) {
    final activeSvc = ref.read(activeServiceProvider).apiValue;
    if (product.serviceType.toLowerCase() != activeSvc) {
      // Strictly refuse mixing products across services
      return;
    }
    final list = [...state.items];
    final targetId = product.id.toString();
    final effectiveVariantName = variantModel?.name ?? variant ?? (product.variants.isNotEmpty ? product.defaultVariant?.name : null);
    final matchedVariant = variantModel ??
        (effectiveVariantName != null
            ? product.variants.where((v) => v.name == effectiveVariantName).firstOrNull
            : product.defaultVariant);
    final effectivePrice = matchedVariant?.price ?? product.price;

    final idx = list.indexWhere((i) => i.product.id.toString() == targetId && i.selectedVariant == effectiveVariantName);

    if (idx != -1) {
      final existing = list[idx];
      list[idx] = CartItemModel(
        product: existing.product,
        quantity: existing.quantity + quantity,
        selectedVariant: existing.selectedVariant,
        variant: variantModel ?? existing.variant ?? matchedVariant,
        overridePrice: matchedVariant?.price ?? existing.overridePrice ?? effectivePrice,
      );
    } else {
      list.add(CartItemModel(
        product: product,
        quantity: quantity,
        selectedVariant: effectiveVariantName,
        variant: variantModel ?? matchedVariant,
        overridePrice: effectivePrice,
      ));
    }

    state = state.copyWith(items: list);
    _saveCart();
    _revalidateCouponSilently();
  }

  void updateQuantity(dynamic productId, int newQuantity, {String? variant}) {
    final targetId = productId.toString();
    if (newQuantity <= 0) {
      removeFromCart(targetId, variant: variant);
      return;
    }

    final list = [...state.items];
    final idx = list.indexWhere((i) => i.product.id.toString() == targetId && i.selectedVariant == variant);

    if (idx != -1) {
      final existing = list[idx];
      list[idx] = CartItemModel(
        product: existing.product,
        quantity: newQuantity,
        selectedVariant: existing.selectedVariant,
        variant: existing.variant,
        overridePrice: existing.overridePrice,
      );
      state = state.copyWith(items: list);
      _saveCart();
      _revalidateCouponSilently();
    }
  }

  void removeFromCart(dynamic productId, {String? variant}) {
    final targetId = productId.toString();
    final list = state.items.where((i) => !(i.product.id.toString() == targetId && i.selectedVariant == variant)).toList();
    state = state.copyWith(items: list);
    _saveCart();
    _revalidateCouponSilently();
  }

  int _couponReqSeq = 0;

  void _revalidateCouponSilently() {
    final code = state.appliedCouponCode;
    if (code == null) return;
    if (state.items.isEmpty) {
      removeCoupon();
      return;
    }
    // Skip revalidation if a coupon operation is in progress or already revalidating
    if (_isCouponOpInProgress || _isRevalidating) return;
    _isRevalidating = true;
    final reqSeq = ++_couponReqSeq;
    final reqSvc = ref.read(activeServiceProvider);

    ref.read(apiClientProvider).post(
      ApiEndpoints.validateCoupon,
      data: {
        'code': code,
        'total': state.subtotal,
        'order_amount': state.subtotal,
        'service_type': reqSvc.apiValue,
      },
    ).then((res) {
      if (reqSeq != _couponReqSeq || ref.read(activeServiceProvider) != reqSvc) return;
      final data = res.data;
      if (data != null && data['success'] == true && data['valid'] == true) {
        final discount = double.tryParse((data['discount'] ?? 0).toString()) ?? 0.0;
        state = state.copyWith(discountAmount: discount);
      } else {
        removeCoupon();
      }
    }).catchError((_) {
      if (reqSeq != _couponReqSeq || ref.read(activeServiceProvider) != reqSvc) return;
      if (state.subtotal <= 0) removeCoupon();
    }).whenComplete(() {
      if (reqSeq == _couponReqSeq) _isRevalidating = false;
    });
  }

  Future<bool> applyCoupon(String code) async {
    final clean = code.trim().toUpperCase();
    if (clean.isEmpty) return false;
    if (_isCouponOpInProgress) return false;

    final reqSeq = ++_couponReqSeq;
    final reqSvc = ref.read(activeServiceProvider);
    _isCouponOpInProgress = true;
    state = state.copyWith(isApplyingCoupon: true, couponMessage: null);
    try {
      final api = ref.read(apiClientProvider);
      final res = await api.post(
        ApiEndpoints.validateCoupon,
        data: {
          'code': clean,
          'total': state.subtotal,
          'order_amount': state.subtotal,
          'service_type': reqSvc.apiValue,
        },
      ).timeout(const Duration(seconds: 10));

      if (reqSeq != _couponReqSeq || ref.read(activeServiceProvider) != reqSvc) {
        return false;
      }

      final data = res.data;
      if (data['success'] == true && data['valid'] == true) {
        final discount = double.tryParse((data['discount'] ?? 0).toString()) ?? 0.0;
        state = state.copyWith(
          discountAmount: discount,
          appliedCouponCode: clean,
          couponMessage: data['message'] ?? 'Coupon applied successfully!',
          isApplyingCoupon: false,
        );
        return true;
      } else {
        state = state.copyWith(
          clearCoupon: true,
          couponMessage: data['message'] ?? 'Invalid coupon code',
          isApplyingCoupon: false,
        );
        return false;
      }
    } catch (e) {
      if (reqSeq != _couponReqSeq || ref.read(activeServiceProvider) != reqSvc) {
        return false;
      }
      final errMsg = e.toString().contains('timed out')
          ? 'Network timeout validating coupon. Please try again.'
          : 'Unable to validate coupon with server. Please check connection.';
      state = state.copyWith(
        clearCoupon: true,
        couponMessage: errMsg,
        isApplyingCoupon: false,
      );
      return false;
    } finally {
      if (reqSeq == _couponReqSeq) _isCouponOpInProgress = false;
    }
  }

  void removeCoupon() {
    _isCouponOpInProgress = false;
    state = state.copyWith(
      clearCoupon: true,
      isApplyingCoupon: false,
    );
  }

  void setTip(double amount) {
    // Clamp between 0 and 500
    final clamped = amount.clamp(0.0, 500.0);
    state = state.copyWith(tipAmount: clamped, isCustomTip: false);
  }

  void setCustomTip(double amount) {
    if (amount < 0 || amount > 500) return;
    final rounded = (amount * 100).roundToDouble() / 100;
    state = state.copyWith(tipAmount: rounded, isCustomTip: true);
  }

  void removeTip() {
    state = state.copyWith(tipAmount: 0.0, isCustomTip: false);
  }
}

final cartProvider = StateNotifierProvider<CartNotifier, CartState>((ref) {
  return CartNotifier(ref);
});
