import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../data/models/cart_item_model.dart';
import '../../data/models/product_model.dart';
import '../../providers/cart_provider.dart';
import '../../providers/business_config_provider.dart';
import '../../providers/service_provider.dart';
import '../checkout/checkout_screen.dart';
import 'apply_coupon_screen.dart';
import 'tip_section_widget.dart';

class CartScreen extends ConsumerStatefulWidget {
  final VoidCallback? onContinueShopping;

  const CartScreen({super.key, this.onContinueShopping});

  @override
  ConsumerState<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<CartScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(businessConfigProvider.notifier).fetchDeliveryConfig();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cartState = ref.watch(cartProvider);
    final cartNotifier = ref.read(cartProvider.notifier);
    final svc = ref.watch(activeServiceProvider);
    final isKc = svc.isKc;
    final items = cartState.items;

    return Material(
      color: svc.canvasColor,
      child: SafeArea(
        child: Column(
          children: [
            // 1. Top Bar always visible at top of Cart (Responsive to any screen width)
            _buildTopBar(cartState.totalItemCount, cartNotifier, context, svc),

            // 2. Scrollable Body
            Expanded(
              child: items.isEmpty
                  ? _buildEmptyCartContent(cartNotifier, context, svc)
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      children: [
                        // Subheader: "My Cart (X)" & "Review your items and proceed to checkout"
                        _buildHeaderTitle(cartState.totalItemCount, svc),
                        const SizedBox(height: 10),

                        // Cart Item Cards
                        ...items.map((item) => _buildCartItemCard(item, cartNotifier, svc)),
                        const SizedBox(height: 12),

                        // Apply Coupon Section
                        _buildCouponCard(cartState, cartNotifier, svc),
                        const SizedBox(height: 14),

                        // Tip Your Delivery Partner Section
                        const TipSectionWidget(),
                        const SizedBox(height: 14),

                        // Free Delivery Progress Banner (Dynamic threshold)
                        if (cartState.deliveryChargesEnabled && !cartState.isPickupOnly) ...[
                          _buildFreeDeliveryProgressBanner(cartState, isKc),
                          const SizedBox(height: 14),
                        ],

                        // Order Summary Card
                        _buildOrderSummaryCard(cartState, svc),
                        const SizedBox(height: 16),
                      ],
                    ),
            ),

            // 3. Pinned Bottom Checkout Bar: "Proceed to Checkout  →"
            if (items.isNotEmpty) _buildBottomCheckoutBar(cartState, context, svc),
          ],
        ),
      ),
    );
  }

  // Top App Bar with Logo Emblem, Back button, and Clear Cart (Zero overflow)
  Widget _buildTopBar(int count, CartNotifier notifier, BuildContext context, ThulirvaService svc) {
    final isKc = svc.isKc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: svc.headerColor,
      child: Row(
        children: [
          // Left: Back button (pops or switches to home tab)
          InkWell(
            onTap: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              } else if (widget.onContinueShopping != null) {
                widget.onContinueShopping!();
              }
            },
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(Icons.arrow_back, color: svc.textPrimary, size: 24),
            ),
          ),
          const SizedBox(width: 8),

          // Center: Brand Logo + Text (Flexible + FittedBox guarantees NO overflow)
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(
                        color: isKc ? const Color(0xFFD6A85F) : const Color(0xFFE5EDE2),
                        width: 1.5,
                      ),
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        svc.logoAsset,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Image.asset(svc.logoAsset, fit: BoxFit.contain),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        svc.brandWordmark,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: svc.textPrimary,
                          letterSpacing: 1.2,
                        ),
                      ),
                      Text(
                        '— ${svc.brandTagline} —',
                        style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          color: isKc ? const Color(0xFFD6A85F) : const Color(0xFF8A9A7A),
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Right: Trash Can + "Clear" button
          if (count > 0)
            InkWell(
              onTap: () => notifier.clearCart(),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.delete_outline, color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen, size: 19),
                    const SizedBox(width: 2),
                    Text(
                      'Clear',
                      style: TextStyle(
                        color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            const SizedBox(width: 32),
        ],
      ),
    );
  }

  // Header Title & Subtitle
  Widget _buildHeaderTitle(int count, ThulirvaService svc) {
    return Column(
      children: [
        Text(
          svc.isKc ? 'Kari & Catch Cart ($count)' : 'My Cart ($count)',
          style: TextStyle(
            color: svc.textPrimary,
            fontSize: 22,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          svc.isKc
              ? 'Review your fresh cuts & proceed to slot booking'
              : 'Review your items and proceed to checkout',
          style: TextStyle(
            color: svc.textSecondary,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  // Cart Item Card
  Widget _buildCartItemCard(CartItemModel item, CartNotifier notifier, ThulirvaService svc) {
    final isKc = svc.isKc;
    final prod = item.product;
    final displayName = prod.name.trim().isNotEmpty ? prod.name : 'Fresh Item';
    final variantText = (item.selectedVariant != null && item.selectedVariant!.isNotEmpty)
        ? item.selectedVariant!
        : (prod.weight.isNotEmpty ? prod.weight : 'Standard');
    final displayPrice = item.unitPrice > 0 ? item.unitPrice : (item.overridePrice ?? prod.price);
    final subtitle = (prod.description != null && prod.description!.trim().isNotEmpty)
        ? prod.description!.trim()
        : (isKc
            ? 'Freshly cut & hygienically cleaned'
            : (displayName.toLowerCase().contains('ghee')
                ? 'Traditional Bilona, pure & aromatic'
                : (displayName.toLowerCase().contains('milk')
                    ? 'Fresh cow milk, chilled & pure'
                    : '100% natural, fresh')));

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: svc.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: svc.borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isKc ? 0.35 : 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              color: isKc ? const Color(0xFF191919) : const Color(0xFFEDF7EB),
              borderRadius: BorderRadius.circular(14),
            ),
            clipBehavior: Clip.antiAlias,
            child: _buildItemImage(prod, isKc),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        displayName,
                        style: TextStyle(
                          color: svc.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.favorite_border, color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen, size: 20),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(color: svc.textSecondary, fontSize: 11.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: isKc ? const Color(0xFF191919) : const Color(0xFFEDF7EB),
                    borderRadius: BorderRadius.circular(8),
                    border: isKc ? Border.all(color: const Color(0xFF65512C)) : null,
                  ),
                  child: Text(
                    variantText,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      '₹${displayPrice.toStringAsFixed(0)}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                      ),
                    ),
                    Container(
                      height: 32,
                      decoration: BoxDecoration(
                        color: isKc ? const Color(0xFF191919) : const Color(0xFFEDF7EB),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: isKc ? const Color(0xFFD6A85F) : const Color(0xFFD2E8CB)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: () {
                              notifier.updateQuantity(prod.id, item.quantity - 1, variant: item.selectedVariant);
                            },
                            borderRadius: BorderRadius.circular(16),
                            child: SizedBox(
                              width: 32,
                              height: 32,
                              child: Center(
                                child: Icon(Icons.remove, size: 14, color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(
                              '${item.quantity}',
                              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: svc.textPrimary),
                            ),
                          ),
                          InkWell(
                            onTap: () {
                              notifier.addToCart(prod, variant: item.selectedVariant, variantModel: item.variant);
                            },
                            borderRadius: BorderRadius.circular(16),
                            child: SizedBox(
                              width: 32,
                              height: 32,
                              child: Center(
                                child: Icon(Icons.add, size: 14, color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Coupon Card
  Widget _buildCouponCard(CartState state, CartNotifier notifier, ThulirvaService svc) {
    final isKc = svc.isKc;
    final hasCoupon = state.appliedCouponCode != null;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: svc.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: hasCoupon
              ? (isKc ? const Color(0xFFD6A85F) : const Color(0xFFC8E6C9))
              : svc.borderColor,
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ApplyCouponScreen()),
              );
            },
            borderRadius: BorderRadius.circular(12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isKc ? const Color(0xFF191919) : const Color(0xFFFAF7EE),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen, width: 1.2),
                  ),
                  child: Center(
                    child: Icon(Icons.percent, color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen, size: 20),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Apply Coupon',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: svc.textPrimary),
                      ),
                      Text(
                        'Have a coupon code? Apply it here.',
                        style: TextStyle(fontSize: 11.5, color: svc.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (hasCoupon)
                  TextButton(
                    onPressed: () => notifier.removeCoupon(),
                    child: const Text('Remove', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w700, fontSize: 12)),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: isKc ? const Color(0xFFD6A85F) : const Color(0xFFEDF7EB),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Apply',
                          style: TextStyle(
                            color: isKc ? const Color(0xFF101010) : AppColors.forestGreen,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.chevron_right,
                          size: 16,
                          color: isKc ? const Color(0xFF101010) : AppColors.forestGreen,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (hasCoupon) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5E9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.check_circle, color: Color(0xFF2E7D32), size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Coupon "${state.appliedCouponCode}" applied! Saved ₹${state.discountAmount.toStringAsFixed(0)}',
                      style: const TextStyle(color: Color(0xFF1B5E20), fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFreeDeliveryProgressBanner(CartState state, bool isKc) {
    final isFree = state.subtotal >= state.freeDeliveryThreshold;
    final needed = (state.freeDeliveryThreshold - state.subtotal).clamp(0.0, state.freeDeliveryThreshold);
    final progress = state.freeDeliveryThreshold > 0
        ? (state.subtotal / state.freeDeliveryThreshold).clamp(0.0, 1.0)
        : 1.0;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isKc
            ? const Color(0xFF222222)
            : (isFree ? const Color(0xFFEDF7EB) : const Color(0xFFF9FDF7)),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isKc
              ? const Color(0xFF65512C)
              : (isFree ? const Color(0xFFC8E6C9) : const Color(0xFFE2EEDF)),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isFree ? Icons.check_circle_rounded : Icons.local_shipping_rounded,
                color: isKc
                    ? const Color(0xFFD6A85F)
                    : (isFree ? const Color(0xFF2E7D32) : AppColors.forestGreen),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isFree
                      ? 'Free Delivery unlocked on this order!'
                      : 'Add ₹${needed.toStringAsFixed(0)} more for FREE Delivery!',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: isKc
                        ? const Color(0xFFF8F4E9)
                        : (isFree ? const Color(0xFF2E7D32) : AppColors.forestGreen),
                  ),
                ),
              ),
            ],
          ),
          if (!isFree) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor: isKc ? const Color(0xFF191919) : const Color(0xFFE2EEDF),
                valueColor: AlwaysStoppedAnimation<Color>(isKc ? const Color(0xFFD6A85F) : const Color(0xFF22C55E)),
                minHeight: 6,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Order Summary Card
  Widget _buildOrderSummaryCard(CartState state, ThulirvaService svc) {
    final isKc = svc.isKc;
    return Container(
      decoration: BoxDecoration(
        color: svc.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: svc.borderColor, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: isKc ? const Color(0xFF191919) : const Color(0xFFEDF7EB),
            child: Row(
              children: [
                Icon(
                  isKc ? Icons.receipt_long_rounded : Icons.eco,
                  size: 20,
                  color: isKc ? const Color(0xFFD6A85F) : const Color(0xFF4CAF50),
                ),
                const SizedBox(width: 8),
                Text(
                  'Order Summary',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: svc.textPrimary),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildSummaryLine('Subtotal (${state.totalItemCount} items)', '₹${state.subtotal.toStringAsFixed(0)}', svc: svc),
                const SizedBox(height: 10),
                _buildSummaryLine(
                  'Delivery Charges',
                  state.deliveryCharge == 0 ? 'FREE' : '₹${state.deliveryCharge.toStringAsFixed(0)}',
                  svc: svc,
                  isFree: state.deliveryCharge == 0,
                  showInfo: true,
                ),
                if (state.discountAmount > 0) ...[
                  const SizedBox(height: 10),
                  _buildSummaryLine('Discount', '- ₹${state.discountAmount.toStringAsFixed(0)}', svc: svc, isDiscount: true),
                ],
                if (state.tipAmount > 0) ...[
                  const SizedBox(height: 10),
                  _buildSummaryLine('Tip for Partner', '+ ₹${state.tipAmount.toStringAsFixed(0)}', svc: svc, isTip: true),
                ],
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Divider(color: svc.borderColor, height: 1),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total Amount',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5, color: svc.textPrimary),
                    ),
                    Text(
                      '₹${state.grandTotal.toStringAsFixed(0)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 21,
                        color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryLine(String label, String value, {required ThulirvaService svc, bool isFree = false, bool isDiscount = false, bool isTip = false, bool showInfo = false}) {
    final isKc = svc.isKc;
    return Row(
      children: [
        Expanded(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 13.5, color: svc.textSecondary, fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (showInfo) ...[
                const SizedBox(width: 4),
                Icon(Icons.info_outline, size: 14, color: svc.textSecondary),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: (isFree || isDiscount || isTip)
                ? (isKc ? const Color(0xFFD6A85F) : const Color(0xFF2E7D32))
                : svc.textPrimary,
          ),
        ),
      ],
    );
  }

  // Pinned Bottom Checkout Bar
  Widget _buildBottomCheckoutBar(CartState cartState, BuildContext context, ThulirvaService svc) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      decoration: BoxDecoration(
        color: svc.headerColor,
        border: svc.isKc ? const Border(top: BorderSide(color: Color(0xFF65512C))) : null,
      ),
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: ElevatedButton(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CheckoutScreen()),
            );
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: svc.buttonBg,
            foregroundColor: svc.buttonFg,
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  svc.isKc ? 'Select Pre-Order Slot' : 'Proceed to Checkout',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.2),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Empty Cart Content
  Widget _buildEmptyCartContent(CartNotifier cartNotifier, BuildContext context, ThulirvaService svc) {
    final isKc = svc.isKc;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isKc)
              Container(
                width: 112,
                height: 112,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFD6A85F), width: 2.5),
                ),
                child: ClipOval(
                  child: Image.asset(
                    'assets/images/kari_and_catch_logo.png',
                    fit: BoxFit.contain,
                  ),
                ),
              )
            else
              SizedBox(
                width: 200,
                height: 160,
                child: Image.asset(
                  'assets/images/orders_empty_box.png',
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.shopping_cart_outlined,
                    size: 72,
                    color: AppColors.forestGreen,
                  ),
                ),
              ),
            const SizedBox(height: 18),
            Text(
              isKc ? 'No Fresh Cuts in Cart' : 'Your Cart is Empty',
              style: TextStyle(
                color: svc.textPrimary,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isKc
                  ? 'Add fresh chicken, mutton, fish, prawns & ready-to-cook packs for your next pre-order slot.'
                  : 'Add fresh cow milk, bilona ghee, paneer, and groceries to your cart.',
              textAlign: TextAlign.center,
              style: TextStyle(color: svc.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: 190,
              height: 46,
              child: ElevatedButton(
                onPressed: widget.onContinueShopping ?? () {
                  if (Navigator.canPop(context)) Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: svc.buttonBg,
                  foregroundColor: svc.buttonFg,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                ),
                child: Text(
                  isKc ? 'Browse Cuts →' : 'Shop Now →',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemImage(ProductModel prod, bool isKc) {
    if (prod.fullImageUrl.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: prod.fullImageUrl,
        fit: BoxFit.cover,
        placeholder: (_, __) => Container(
          color: isKc ? const Color(0xFF191919) : const Color(0xFFEDF7EB),
          child: Center(
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
              ),
            ),
          ),
        ),
        errorWidget: (_, __, ___) => _buildFallback(prod, isKc),
      );
    }
    return _buildFallback(prod, isKc);
  }

  Widget _buildFallback(ProductModel prod, bool isKc) {
    if (isKc) {
      return Container(
        color: const Color(0xFF191919),
        padding: const EdgeInsets.all(10),
        child: Image.asset(
          'assets/images/kari_and_catch_logo.png',
          fit: BoxFit.contain,
        ),
      );
    }
    String asset = 'assets/images/products/fresh_cow_milk.jpg';
    final nameLower = prod.name.toLowerCase();
    if (nameLower.contains('ghee')) {
      asset = 'assets/images/products/pure_cow_ghee.jpg';
    } else if (nameLower.contains('paneer')) {
      asset = 'assets/images/products/fresh_paneer.jpg';
    } else if (nameLower.contains('oil') || nameLower.contains('masala')) {
      asset = 'assets/images/products/product_lineup.jpg';
    }

    return Image.asset(
      asset,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        color: const Color(0xFFEDF7EB),
        child: const Center(
          child: Icon(Icons.shopping_bag_outlined, color: AppColors.forestGreen, size: 28),
        ),
      ),
    );
  }
}
