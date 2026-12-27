import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_typography.dart';
import '../../core/services/cart_notification_service.dart';
import '../../data/models/product_model.dart';
import '../../providers/cart_provider.dart';
import '../../providers/product_provider.dart';
import '../cart/cart_screen.dart';
import '../widgets/product_card.dart';
import '../widgets/product_image_frame.dart';
import '../widgets/quantity_selector.dart';
import 'products_list_screen.dart';

class ProductDetailsScreen extends ConsumerStatefulWidget {
  final ProductModel product;

  const ProductDetailsScreen({super.key, required this.product});

  @override
  ConsumerState<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends ConsumerState<ProductDetailsScreen> {
  int _quantity = 1;
  int _activeImageIdx = 0;
  ProductVariantModel? _selectedVariant;
  String? _selectedCut;
  String? _selectedCleaning;
  bool _isFavorite = false;

  Future<void> _shareProduct(ProductModel p, bool isKc) async {
    final price = (_selectedVariant?.price ?? p.price).toStringAsFixed(0);
    final brand = isKc ? 'Kari & Catch — Meat & Seafood' : 'THULIRVA — Dairy & Agro';
    final desc = (p.shortDescription?.trim().isNotEmpty == true)
        ? p.shortDescription!.trim()
        : (p.description?.trim().isNotEmpty == true
            ? p.description!.trim()
            : (isKc
                ? 'Freshly cut & hygienically cleaned to order.'
                : 'Fresh, pure farm produce delivered to your doorstep.'));
    final msg = '$brand\n${p.name} — ₹$price\n$desc\n\nShop now: ${p.publicShareUrl}';
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: msg,
          subject: '${p.name} | $brand',
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Link ready: ${p.publicShareUrl}')),
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _selectedVariant = p.defaultVariant ?? (p.variants.isNotEmpty ? p.variants.first : null);
    if (p.cutOptions.isNotEmpty) _selectedCut = p.cutOptions.first.toString();
    if (p.cleaningOptions.isNotEmpty) _selectedCleaning = p.cleaningOptions.first.toString();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final isKc = p.serviceType == 'meat_seafood';
    final bgColor = isKc ? const Color(0xFF101010) : Colors.white;
    final headerColor = isKc ? const Color(0xFF191919) : Colors.white;
    final cardBg = isKc ? const Color(0xFF222222) : AppColors.lightCream;
    final textPrimary = isKc ? const Color(0xFFF8F4E9) : AppColors.textDark;
    final textMuted = isKc ? const Color(0xFFBDB8AC) : AppColors.textMid;
    final accent = isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen;
    final borderClr = isKc ? const Color(0xFF65512C) : AppColors.border;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        iconTheme: IconThemeData(color: textPrimary),
        title: Text(p.name, style: AppTypography.displaySmall.copyWith(fontSize: 18, color: textPrimary)),
        backgroundColor: headerColor,
        actions: [
          IconButton(
            icon: Icon(
              _isFavorite ? Icons.favorite : Icons.favorite_border,
              color: _isFavorite ? AppColors.cancelled : accent,
            ),
            onPressed: () {
              setState(() => _isFavorite = !_isFavorite);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(_isFavorite ? 'Added to wishlist' : 'Removed from wishlist'),
                  duration: const Duration(seconds: 1),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Share Product',
            icon: Icon(Icons.share_outlined, color: accent),
            onPressed: () => _shareProduct(p, isKc),
          ),
          Consumer(
            builder: (context, ref, _) {
              final cartCount = ref.watch(cartProvider).totalItemCount;
              return IconButton(
                tooltip: 'Shopping Cart',
                icon: Badge(
                  isLabelVisible: cartCount > 0,
                  backgroundColor: AppColors.cancelled,
                  label: Text(
                    '$cartCount',
                    style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                  child: Icon(Icons.shopping_cart_outlined, color: accent),
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const CartScreen()),
                  );
                },
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Product Image Showcase / Gallery (Responsive & never cropped)
                  Builder(
                    builder: (context) {
                      final gallery = p.fullGalleryUrls;
                      final frameBg = isKc ? const Color(0xFF191919) : const Color(0xFFFAF8EF);
                      if (gallery.length <= 1) {
                        return ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 280),
                          child: ProductImageFrame.forProduct(
                            product: p,
                            aspectRatio: 4 / 3,
                            fit: BoxFit.contain,
                            padding: const EdgeInsets.all(12),
                            backgroundColor: frameBg,
                            borderRadius: BorderRadius.zero,
                          ),
                        );
                      }
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: 260,
                            child: PageView.builder(
                              itemCount: gallery.length,
                              onPageChanged: (i) => setState(() => _activeImageIdx = i),
                              itemBuilder: (_, idx) => ProductImageFrame(
                                product: p,
                                imageUrl: gallery[idx],
                                aspectRatio: 4 / 3,
                                fit: BoxFit.contain,
                                padding: const EdgeInsets.all(12),
                                backgroundColor: frameBg,
                                borderRadius: BorderRadius.zero,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(
                                gallery.length,
                                (i) => Container(
                                  width: _activeImageIdx == i ? 18 : 6,
                                  height: 6,
                                  margin: const EdgeInsets.symmetric(horizontal: 3),
                                  decoration: BoxDecoration(
                                    color: _activeImageIdx == i ? accent : borderClr,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),

                  Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Category Badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: isKc ? const Color(0xFF2A2215) : AppColors.paleGreen,
                            borderRadius: BorderRadius.circular(12),
                            border: isKc ? Border.all(color: const Color(0xFF65512C)) : null,
                          ),
                          child: Text(
                            p.category.toUpperCase(),
                            style: TextStyle(
                              color: accent,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Title & Subtitle
                        Text(
                          p.name,
                          style: AppTypography.displayMedium.copyWith(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isKc ? 'Freshly Cut & Hygienically Cleaned' : 'Soft, Fresh & Pure',
                          style: AppTypography.bodySmall.copyWith(
                            color: textMuted,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Dynamic Price & Compare Price
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '₹${(_selectedVariant?.price ?? p.price).toStringAsFixed(0)}',
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                color: isKc ? accent : AppColors.textDark,
                              ),
                            ),
                            if ((_selectedVariant?.comparePrice ?? p.comparePrice) != null &&
                                (_selectedVariant?.comparePrice ?? p.comparePrice)! > (_selectedVariant?.price ?? p.price)) ...[
                              const SizedBox(width: 10),
                              Text(
                                '₹${(_selectedVariant?.comparePrice ?? p.comparePrice)!.toStringAsFixed(0)}',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: textMuted,
                                  decoration: TextDecoration.lineThrough,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Dynamic Available Variants Chips
                        if (p.variants.isNotEmpty) ...[
                          Text(
                            'Select Weight / Size:',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textMuted),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: p.variants.map((v) {
                              final isSel = _selectedVariant?.id == v.id;
                              final inStock = v.stock > 0;
                              return ChoiceChip(
                                label: Text('${v.name} • ₹${v.price.toStringAsFixed(0)}'),
                                selected: isSel,
                                onSelected: inStock ? (_) => setState(() => _selectedVariant = v) : null,
                                selectedColor: accent,
                                backgroundColor: inStock ? (isKc ? const Color(0xFF222222) : Colors.white) : (isKc ? const Color(0xFF191919) : const Color(0xFFF3F3F3)),
                                labelStyle: TextStyle(
                                  color: isSel ? (isKc ? const Color(0xFF101010) : Colors.white) : (inStock ? textPrimary : Colors.grey),
                                  fontWeight: isSel ? FontWeight.w700 : FontWeight.w600,
                                  fontSize: 12.5,
                                ),
                                side: BorderSide(
                                  color: isSel ? accent : borderClr,
                                  width: isSel ? 1.5 : 1,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                showCheckmark: false,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 16),
                        ],
                        const SizedBox(height: 8),

                        if (p.cutOptions.isNotEmpty) ...[
                          Text('Cut Preference', style: AppTypography.titleSmall.copyWith(fontWeight: FontWeight.w800, color: textPrimary)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: p.cutOptions.map((c) {
                              final label = c.toString();
                              final sel = _selectedCut == label;
                              return ChoiceChip(
                                label: Text(label),
                                selected: sel,
                                onSelected: (_) => setState(() => _selectedCut = label),
                                selectedColor: const Color(0xFFD6A85F),
                                backgroundColor: isKc ? const Color(0xFF222222) : Colors.white,
                                labelStyle: TextStyle(
                                  color: sel ? const Color(0xFF101010) : textPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                                side: BorderSide(color: sel ? const Color(0xFFD6A85F) : borderClr),
                                showCheckmark: false,
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 14),
                        ],
                        if (p.cleaningOptions.isNotEmpty) ...[
                          Text('Cleaning Preference', style: AppTypography.titleSmall.copyWith(fontWeight: FontWeight.w800, color: textPrimary)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: p.cleaningOptions.map((c) {
                              final label = c.toString();
                              final sel = _selectedCleaning == label;
                              return ChoiceChip(
                                label: Text(label),
                                selected: sel,
                                onSelected: (_) => setState(() => _selectedCleaning = label),
                                selectedColor: const Color(0xFFD6A85F),
                                backgroundColor: isKc ? const Color(0xFF222222) : Colors.white,
                                labelStyle: TextStyle(
                                  color: sel ? const Color(0xFF101010) : textPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                                side: BorderSide(color: sel ? const Color(0xFFD6A85F) : borderClr),
                                showCheckmark: false,
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 14),
                        ],
                        // Stock availability indicator
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: ((_selectedVariant?.stock ?? p.stock) > 0)
                                ? (isKc ? const Color(0xFF1E3324) : const Color(0xFFE8F5E9))
                                : (isKc ? const Color(0xFF3A1A1A) : const Color(0xFFFEE2E2)),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            ((_selectedVariant?.stock ?? p.stock) > 0)
                                ? 'In Stock (${_selectedVariant?.stock ?? p.stock} available)'
                                : 'Currently Out of Stock',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: ((_selectedVariant?.stock ?? p.stock) > 0)
                                  ? (isKc ? const Color(0xFF86EFAC) : const Color(0xFF15803D))
                                  : (isKc ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C)),
                            ),
                          ),
                        ),
                        // Description
                        Text(
                          p.description != null && p.description!.isNotEmpty
                              ? p.description!
                              : (isKc
                                  ? 'Freshly cut and hygienically cleaned to order for your scheduled delivery slot.'
                                  : 'Fresh, pure, and carefully sourced with zero preservatives for your family.'),
                          style: AppTypography.bodyMedium.copyWith(
                            color: textMuted,
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Feature Badges
                        if (p.featureBadges.isNotEmpty) ...[
                          Wrap(
                            alignment: WrapAlignment.spaceAround,
                            spacing: 12,
                            runSpacing: 12,
                            children: p.featureBadges.where((b) {
                              if (b is Map && b['enabled'] == false) return false;
                              return true;
                            }).map((b) {
                              final icon = (b is Map ? b['icon'] : (isKc ? '🔪' : '🌿'))?.toString() ?? (isKc ? '🔪' : '🌿');
                              final title = (b is Map ? (b['text'] ?? b['title']) : b)?.toString() ?? '';
                              return _buildFeatureBadge(icon, title, isKc);
                            }).toList(),
                          ),
                          const SizedBox(height: 24),
                        ] else ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: isKc
                                ? [
                                    _buildFeatureBadge('🧊', 'Chilled Fresh', true),
                                    _buildFeatureBadge('🛡️', 'Antibiotic Free', true),
                                    _buildFeatureBadge('🔪', 'Cut to Order', true),
                                  ]
                                : [
                                    _buildFeatureBadge('🌿', '100% Natural', false),
                                    _buildFeatureBadge('🛡️', 'No Preservatives', false),
                                    _buildFeatureBadge('🐄', 'Fresh', false),
                                  ],
                          ),
                          const SizedBox(height: 24),
                        ],

                        // Key Highlights
                        if (p.highlights.isNotEmpty) ...[
                          Text(
                            'Key Highlights',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: textPrimary),
                          ),
                          const SizedBox(height: 10),
                          ...p.highlights.map((h) => Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2, right: 8),
                                      child: Icon(isKc ? Icons.check_circle_outline : Icons.eco_rounded, size: 15, color: accent),
                                    ),
                                    Expanded(
                                      child: Text(h, style: TextStyle(fontSize: 13, color: textMuted, height: 1.4)),
                                    ),
                                  ],
                                ),
                              )),
                          const SizedBox(height: 20),
                        ],

                        // Ingredients
                        if (p.ingredientsEnabled && p.ingredients.isNotEmpty) ...[
                          Text(
                            isKc ? 'Ingredients / Marinade' : 'Pure Ingredients',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: textPrimary),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: borderClr),
                            ),
                            child: Text(
                              p.ingredients.join(', '),
                              style: TextStyle(fontSize: 13, color: textPrimary, fontWeight: FontWeight.w500),
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],

                        // Storage & Usage Instructions
                        if (p.storageInstructions.isNotEmpty || p.usageInstructions.isNotEmpty) ...[
                          Text(
                            'Storage & Usage',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: textPrimary),
                          ),
                          const SizedBox(height: 8),
                          if (p.storageInstructions.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                'Storage: ${p.storageInstructions}',
                                style: TextStyle(fontSize: 12.5, color: textMuted, height: 1.4),
                              ),
                            ),
                          if (p.usageInstructions.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                'Usage: ${p.usageInstructions}',
                                style: TextStyle(fontSize: 12.5, color: textMuted, height: 1.4),
                              ),
                            ),
                          const SizedBox(height: 20),
                        ],

                        // Quality Guarantee Card
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isKc ? const Color(0xFF222222) : const Color(0xFFF0FDF4),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: isKc ? const Color(0xFF65512C) : const Color(0xFF86EFAC)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.verified_user_outlined, color: accent, size: 18),
                                  const SizedBox(width: 8),
                                  Text(
                                    p.refundPolicy != null
                                        ? '${p.refundPolicy!['type'] ?? 'Quality Assurance'}'
                                        : (isKc ? 'Kari & Catch Freshness Guarantee' : 'THULIRVA Farm Purity Guarantee'),
                                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: accent),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                p.refundPolicy != null
                                    ? '${p.refundPolicy!['condition'] ?? '100% refund or replacement if not satisfied upon delivery.'}'
                                    : (isKc
                                        ? 'Cut fresh for your scheduled slot. Instant replacement or refund if quality or temperature is compromised upon delivery.'
                                        : 'Instant replacement or 100% wallet refund if milk or produce arrives damaged or compromised upon delivery inspection.'),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isKc ? const Color(0xFFBDB8AC) : const Color(0xFF166534),
                                  height: 1.4,
                                ),
                              ),
                              if (p.refundPolicy != null && p.refundPolicy!['window_hours'] != null) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Icon(Icons.schedule_rounded, size: 14, color: accent),
                                    const SizedBox(width: 5),
                                    Expanded(
                                      child: Text(
                                        'Claim window: within ${p.refundPolicy!['window_hours']} hours of delivery',
                                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: accent),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),

                        const SizedBox(height: 24),

                        // Related Products Section
                        _buildRelatedProductsSection(context, ref, p),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom Add to Cart Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: headerColor,
              border: Border(top: BorderSide(color: borderClr, width: 1)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isKc ? 0.45 : 0.08),
                  blurRadius: 10,
                  offset: const Offset(0, -3),
                ),
              ],
            ),
            child: SafeArea(
              child: Row(
                children: [
                  QuantitySelector(
                    quantity: _quantity,
                    onQuantityChanged: (val) => setState(() => _quantity = val),
                    minQuantity: 1,
                    maxQuantity: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: (_selectedVariant?.stock ?? p.stock) > 0
                            ? () {
                                final prefs = [
                                  if (_selectedCut != null && _selectedCut!.trim().isNotEmpty) _selectedCut!.trim(),
                                  if (_selectedCleaning != null && _selectedCleaning!.trim().isNotEmpty) _selectedCleaning!.trim(),
                                ].join(' • ');
                                ref.read(cartProvider.notifier).addToCart(
                                      p,
                                      quantity: _quantity,
                                      variant: prefs.isNotEmpty ? prefs : null,
                                      variantModel: _selectedVariant,
                                    );
                                CartNotificationService.show(productName: p.name);
                                Navigator.pop(context);
                              }
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: isKc ? const Color(0xFF101010) : Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text(
                          (_selectedVariant?.stock ?? p.stock) > 0 ? 'Add to Cart' : 'Out of Stock',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureBadge(String icon, String title, bool isKc) {
    return Column(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: isKc ? const Color(0xFF222222) : AppColors.paleGreen,
            shape: BoxShape.circle,
            border: Border.all(
              color: isKc ? const Color(0xFF65512C) : AppColors.softGreen,
              width: 1.5,
            ),
          ),
          alignment: Alignment.center,
          child: Text(icon, style: const TextStyle(fontSize: 22)),
        ),
        const SizedBox(height: 6),
        Text(
          title,
          textAlign: TextAlign.center,
          style: AppTypography.bodySmall.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 11,
            color: isKc ? const Color(0xFFF8F4E9) : AppColors.textDark,
          ),
        ),
      ],
    );
  }

  Widget _buildRelatedProductsSection(BuildContext context, WidgetRef ref, ProductModel currentProduct) {
    final allProducts = ref.watch(productProvider).allProducts
        .where((prod) => prod.serviceType == currentProduct.serviceType)
        .toList();
    final related = allProducts
        .where((prod) => prod.id != currentProduct.id && prod.category == currentProduct.category)
        .toList();
    final items = related.isNotEmpty
        ? related
        : allProducts.where((prod) => prod.id != currentProduct.id).take(6).toList();

    if (items.isEmpty) return const SizedBox.shrink();

    final isKc = currentProduct.serviceType == 'meat_seafood';
    final accent = isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Related Products',
              style: TextStyle(
                color: isKc ? const Color(0xFFF8F4E9) : AppColors.forestGreen,
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProductsListScreen()),
                );
              },
              child: Text(
                'View All →',
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length > 4 ? 4 : items.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.72,
          ),
          itemBuilder: (context, index) {
            return ProductCard(product: items[index]);
          },
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
