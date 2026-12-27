import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../data/models/category_model.dart';
import '../../../providers/service_provider.dart';
import '../../products/products_list_screen.dart';

class HomeCategoryCard extends ConsumerWidget {
  final CategoryModel category;
  final VoidCallback? onTap;

  const HomeCategoryCard({
    super.key,
    required this.category,
    this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final svc = ref.watch(activeServiceProvider);
    final isKc = svc.isKc;
    final displayName = category.displayName.isNotEmpty ? category.displayName : category.name;

    return GestureDetector(
      onTap: onTap ??
          () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProductsListScreen(categoryName: category.name),
              ),
            );
          },
      child: Container(
        width: 100,
        decoration: BoxDecoration(
          color: isKc ? const Color(0xFF222222) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isKc ? const Color(0xFF65512C) : const Color(0xFFE5EDE2), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isKc ? 0.35 : 0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              height: 68,
              width: double.infinity,
              child: (!category.hasCustomImage || category.mobileImageUrl.isEmpty)
                  ? Container(
                      color: isKc ? const Color(0xFF191919) : const Color(0xFFF0F6EE),
                      child: Center(
                        child: Text(category.emoji ?? (isKc ? '🥩' : '🥛'), style: const TextStyle(fontSize: 28)),
                      ),
                    )
                  : CachedNetworkImage(
                      imageUrl: category.mobileImageUrl,
                      cacheKey: '${category.serviceType}_${category.id}_${category.updatedAt ?? category.mobileImageUrl}',
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(
                        color: isKc ? const Color(0xFF191919) : const Color(0xFFF3F7F2),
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
                      errorWidget: (_, __, ___) => Container(
                        color: isKc ? const Color(0xFF191919) : const Color(0xFFF0F6EE),
                        child: Center(
                          child: Text(category.emoji ?? (isKc ? '🥩' : '🥛'), style: const TextStyle(fontSize: 28)),
                        ),
                      ),
                    ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Center(
                  child: Text(
                    displayName,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isKc ? const Color(0xFFF8F4E9) : AppColors.forestGreen,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

