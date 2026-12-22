import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../providers/service_provider.dart';

class ServiceSwitcherBar extends ConsumerWidget {
  final int dailyCartCount;
  final int meatCartCount;
  final VoidCallback? onSwitched;

  const ServiceSwitcherBar({
    super.key,
    this.dailyCartCount = 0,
    this.meatCartCount = 0,
    this.onSwitched,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeServiceProvider);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: const BoxDecoration(
        color: Color(0xFFFAF8EF),
        border: Border(bottom: BorderSide(color: Color(0xFFEADBBE))),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ServicePill(
              service: ThulirvaService.dailyEssentials,
              isActive: active == ThulirvaService.dailyEssentials,
              cartCount: dailyCartCount,
              onTap: () {
                ref
                    .read(activeServiceProvider.notifier)
                    .setService(ThulirvaService.dailyEssentials);
                onSwitched?.call();
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _ServicePill(
              service: ThulirvaService.meatSeafood,
              isActive: active == ThulirvaService.meatSeafood,
              cartCount: meatCartCount,
              onTap: () {
                ref
                    .read(activeServiceProvider.notifier)
                    .setService(ThulirvaService.meatSeafood);
                onSwitched?.call();
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ServicePill extends StatelessWidget {
  final ThulirvaService service;
  final bool isActive;
  final int cartCount;
  final VoidCallback onTap;

  const _ServicePill({
    required this.service,
    required this.isActive,
    required this.cartCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFF173F2D) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isActive ? const Color(0xFFC2A649) : const Color(0xFFD9CBA8),
            width: 1.5,
          ),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: const Color(0xFF173F2D).withValues(alpha: 0.18),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ]
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFC2A649), width: 1.5),
                color: const Color(0xFFFAF8EF),
              ),
              child: ClipOval(
                child: Image.asset(
                  service.logoAsset,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Icon(
                    service == ThulirvaService.meatSeafood
                        ? Icons.set_meal
                        : Icons.local_grocery_store,
                    size: 18,
                    color: const Color(0xFF173F2D),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    service.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isActive ? Colors.white : const Color(0xFF173F2D),
                    ),
                  ),
                  Text(
                    service.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: isActive
                          ? const Color(0xFFEADBBE)
                          : const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            if (cartCount > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFD97706),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$cartCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

