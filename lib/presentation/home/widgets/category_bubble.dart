import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../data/models/category_model.dart';
import '../../../providers/service_provider.dart';

class CategoryBubble extends ConsumerWidget {
  final CategoryModel category;
  final bool isSelected;
  final VoidCallback onTap;

  const CategoryBubble({
    super.key,
    required this.category,
    this.isSelected = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final svc = ref.watch(activeServiceProvider);
    final isKc = svc.isKc;
    final fallbackEmoji = category.emoji ?? (isKc ? '🥩' : '🥛');

    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: isSelected
                  ? (isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen)
                  : (isKc ? const Color(0xFF222222) : Colors.white),
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected
                    ? (isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen)
                    : (isKc ? const Color(0xFF65512C) : AppColors.border),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: (isKc ? Colors.black : AppColors.forestGreen).withValues(alpha: isKc ? 0.3 : 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: (category.hasCustomImage && category.mobileImageUrl.isNotEmpty)
                ? CachedNetworkImage(
                    imageUrl: category.mobileImageUrl,
                    cacheKey: '${category.serviceType}_${category.id}_${category.updatedAt ?? category.mobileImageUrl}',
                    fit: BoxFit.cover,
                    placeholder: (_, __) => Center(
                      child: Text(fallbackEmoji, style: const TextStyle(fontSize: 24)),
                    ),
                    errorWidget: (_, __, ___) => Center(
                      child: Text(fallbackEmoji, style: const TextStyle(fontSize: 24)),
                    ),
                  )
                : Center(
                    child: Text(
                      fallbackEmoji,
                      style: const TextStyle(fontSize: 24),
                    ),
                  ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: 68,
            child: Text(
              category.name,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodySmall.copyWith(
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected
                    ? (isKc ? const Color(0xFFD6A85F) : AppColors.forestGreen)
                    : svc.textPrimary,
                fontSize: 11.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
