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
    final isKc = active.isKc;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isKc ? const Color(0xFF191919) : const Color(0xFFFAF8EF),
        border: Border(bottom: BorderSide(color: isKc ? const Color(0xFF65512C) : const Color(0xFFEADBBE))),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ServicePill(
              service: ThulirvaService.dailyEssentials,
              isActive: active == ThulirvaService.dailyEssentials,
              darkBar: isKc,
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
              darkBar: isKc,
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
  final bool darkBar;
  final int cartCount;
  final VoidCallback onTap;

  const _ServicePill({
    required this.service,
    required this.isActive,
    required this.darkBar,
    required this.cartCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeBg = service.isKc ? const Color(0xFFD6A85F) : const Color(0xFF173F2D);
    final activeFg = service.isKc ? const Color(0xFF101010) : Colors.white;
    final activeSub = service.isKc ? const Color(0xFF2B2111) : const Color(0xFFEADBBE);
    final inactiveBg = darkBar ? const Color(0xFF222222) : Colors.white;
    final inactiveFg = darkBar ? const Color(0xFFF8F4E9) : const Color(0xFF173F2D);
    final inactiveSub = darkBar ? const Color(0xFFBDB8AC) : const Color(0xFF64748B);
    final borderCol = isActive
        ? (service.isKc ? const Color(0xFFF8F4E9) : const Color(0xFFC2A649))
        : (darkBar ? const Color(0xFF65512C) : const Color(0xFFD9CBA8));

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? activeBg : inactiveBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderCol, width: 1.4),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: (service.isKc ? const Color(0xFFD6A85F) : const Color(0xFF173F2D)).withValues(alpha: 0.22),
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
                border: Border.all(color: service.isKc ? const Color(0xFF65512C) : const Color(0xFFC2A649), width: 1.4),
                color: Colors.white,
              ),
              child: ClipOval(
                child: Image.asset(
                  service.logoAsset,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Icon(
                    service.isKc ? Icons.set_meal : Icons.local_grocery_store,
                    size: 18,
                    color: service.primaryColor,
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
                      fontWeight: FontWeight.w800,
                      color: isActive ? activeFg : inactiveFg,
                    ),
                  ),
                  Text(
                    service.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      color: isActive ? activeSub : inactiveSub,
                    ),
                  ),
                ],
              ),
            ),
            if (cartCount > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: service.isKc && isActive ? const Color(0xFF101010) : const Color(0xFFD97706),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$cartCount',
                  style: TextStyle(
                    color: service.isKc && isActive ? const Color(0xFFD6A85F) : Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

