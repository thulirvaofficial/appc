import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_dimensions.dart';
import '../../core/constants/app_typography.dart';
import '../../core/services/cart_notification_service.dart';
import '../../data/models/product_model.dart';
import '../../providers/cart_provider.dart';
import '../../providers/service_provider.dart';
import '../../providers/settings_provider.dart';
import '../products/product_details_screen.dart';
import 'product_image_frame.dart';

class ProductCard extends ConsumerWidget {
  final ProductModel product;
  final bool isHorizontal;
  final bool showAddText;

  const ProductCard({
    super.key,
    required this.product,
    this.isHorizontal = false,
    this.showAddText = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final svc = ref.watch(activeServiceProvider);
    final isKc = svc.isKc;
    final isPickupOnly = ref.watch(settingsProvider).isPickupOnly;
    final inCartQty = ref.watch(cartProvider.notifier).getProductQuantity(product.id);
    final effectiveBadge = isPickupOnly ? 'Pickup Only' : product.badge;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ProductDetailsScreen(product: product),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: isKc ? const Color(0xFF222222) : Colors.white,
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
          border: Border.all(color: isKc ? const Color(0xFF65512C) : AppColors.border, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: isKc ? Colors.black.withValues(alpha: 0.35) : AppColors.forestGreen.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ProductImageFrame.forProduct(
              product: product,
              aspectRatio: 3.0 / 2.0,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppDimensions.radiusLg),
              ),
              fit: BoxFit.contain,
              backgroundColor: isKc ? const Color(0xFF191919) : const Color(0xFFFAF8EF),
              overlay: effectiveBadge != null && effectiveBadge.isNotEmpty
                  ? Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isKc ? const Color(0xFF101010) : (isPickupOnly ? const Color(0xFF1B4332) : AppColors.forestGreen),
                          borderRadius: BorderRadius.circular(12),
                          border: isKc ? Border.all(color: const Color(0xFF65512C)) : null,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.2),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: Text(
                          effectiveBadge,
                          style: TextStyle(
                            color: isKc ? const Color(0xFFD6A85F) : (isPickupOnly ? Colors.white : AppColors.lightGold),
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    )
                  : null,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          product.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.titleSmall.copyWith(
                            color: isKc ? const Color(0xFFF8F4E9) : AppColors.textDark,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          product.weight.isNotEmpty ? product.weight : product.category,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.bodySmall.copyWith(
                            color: isKc ? const Color(0xFFBDB8AC) : AppColors.textLight,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          '₹${product.price.toStringAsFixed(0)}',
                          style: AppTypography.price.copyWith(
                            fontSize: 16,
                            color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                          ),
                        ),
                        inCartQty > 0
                            ? Container(
                                height: 30,
                                decoration: BoxDecoration(
                                  color: isKc ? const Color(0xFF2A2215) : AppColors.paleGreen,
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen, width: 1.2),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    InkWell(
                                      onTap: () {
                                        ref.read(cartProvider.notifier).updateQuantity(
                                              product.id,
                                              inCartQty - 1,
                                              variant: product.variants.isNotEmpty ? product.defaultVariant?.name : null,
                                            );
                                      },
                                      borderRadius: BorderRadius.circular(15),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                                        child: Icon(Icons.remove, size: 14, color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen),
                                      ),
                                    ),
                                    Text(
                                      '$inCartQty',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                        color: isKc ? const Color(0xFFF8F4E9) : AppColors.forestGreen,
                                      ),
                                    ),
                                    InkWell(
                                      onTap: () {
                                        ref.read(cartProvider.notifier).addToCart(product);
                                      },
                                      borderRadius: BorderRadius.circular(15),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                                        child: Icon(Icons.add, size: 14, color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : InkWell(
                                onTap: () {
                                  ref.read(cartProvider.notifier).addToCart(product);
                                  CartNotificationService.show(productName: product.name, context: context);
                                },
                                borderRadius: BorderRadius.circular(showAddText ? 16 : 6),
                                child: showAddText
                                    ? Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                        child: Text(
                                          'Add',
                                          style: TextStyle(
                                            color: isKc ? const Color(0xFF101010) : Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      )
                                    : Container(
                                        width: 30,
                                        height: 30,
                                        decoration: BoxDecoration(
                                          color: isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        alignment: Alignment.center,
                                        child: Icon(
                                          Icons.add_rounded,
                                          color: isKc ? const Color(0xFF101010) : Colors.white,
                                          size: 18,
                                        ),
                                      ),
                              ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
