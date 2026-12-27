import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/storage/storage_service.dart';

enum ThulirvaService {
  dailyEssentials,
  meatSeafood,
}

extension ThulirvaServiceX on ThulirvaService {
  bool get isKc => this == ThulirvaService.meatSeafood;
  bool get subscriptionsEnabled => !isKc;

  /// Canonical backend identifier (backend also accepts dairy_agro alias)
  String get apiValue => isKc ? 'meat_seafood' : 'daily_essentials';

  /// Short display name
  String get title => isKc ? 'Kari & Catch' : 'Thulirva';

  /// Uppercase header wordmark
  String get brandWordmark => isKc ? 'KARI & CATCH' : 'THULIRVA';

  /// Header tagline
  String get brandTagline => isKc ? 'MEAT & SEAFOOD' : 'ROOTED IN NATURE';

  String get subtitle => isKc
      ? 'Meat & Seafood • Pre-Order'
      : 'Dairy & Agro Essentials';

  /// Verified original logos from assets/images/
  String get logoAsset => isKc
      ? 'assets/images/kari_and_catch_logo.png'
      : 'assets/images/logo.png';

  String get searchHint => isKc
      ? 'Search chicken, mutton, fish, prawns...'
      : 'Search fresh milk, eggs, paneer, ghee...';

  // Exact brand palettes
  // Thulirva: Cream, Forest Green & Gold
  // Kari & Catch: #101010, #191919, #222222, #D6A85F, #B89146, #F8F4E9, #BDB8AC, #65512C
  Color get primaryColor => isKc ? const Color(0xFF101010) : const Color(0xFF173F2D);
  Color get headerColor => isKc ? const Color(0xFF191919) : const Color(0xFF173F2D);
  Color get darkColor => isKc ? const Color(0xFF0A0A0A) : const Color(0xFF0F3320);
  Color get accentColor => isKc ? const Color(0xFFD6A85F) : const Color(0xFFE6B943);
  Color get accentSecondary => isKc ? const Color(0xFFB89146) : const Color(0xFF9A7A30);
  Color get canvasColor => isKc ? const Color(0xFF101010) : const Color(0xFFFFF9E9);
  Color get surfaceColor => isKc ? const Color(0xFF191919) : const Color(0xFFFFFFFF);
  Color get cardColor => isKc ? const Color(0xFF222222) : const Color(0xFFFFFFFF);
  Color get textPrimary => isKc ? const Color(0xFFF8F4E9) : const Color(0xFF1E2A18);
  Color get textSecondary => isKc ? const Color(0xFFBDB8AC) : const Color(0xFF627054);
  Color get borderColor => isKc ? const Color(0xFF65512C) : const Color(0xFFDDE8D5);
  Color get buttonBg => isKc ? const Color(0xFFD6A85F) : const Color(0xFF173F2D);
  Color get buttonFg => isKc ? const Color(0xFF101010) : Colors.white;
  Color get navSelectedBg => isKc ? const Color(0xFF2A2215) : const Color(0xFFDDF0D6);
  Color get navActiveColor => isKc ? const Color(0xFFD6A85F) : const Color(0xFF173F2D);
  Color get navInactiveColor => isKc ? const Color(0xFFBDB8AC) : const Color(0xFF6E8072);
  Color get supportEmailColor => accentColor;
  String get supportHeading => isKc ? 'Kari & Catch Support' : 'Thulirva Customer Care';
  String get aboutTitle => isKc ? 'About Kari & Catch' : 'About Thulirva';
}

class ActiveServiceNotifier extends StateNotifier<ThulirvaService> {
  static const _storageKey = 'thulirva_active_service';

  ActiveServiceNotifier() : super(_readInitial());

  static ThulirvaService _readInitial() {
    try {
      final raw = StorageService.getString(_storageKey);
      if (raw == 'meat_seafood') return ThulirvaService.meatSeafood;
    } catch (_) {}
    return ThulirvaService.dailyEssentials;
  }

  void setService(ThulirvaService svc) {
    if (state == svc) return;
    state = svc;
    StorageService.setString(_storageKey, svc.apiValue);
  }
}

final activeServiceProvider =
    StateNotifierProvider<ActiveServiceNotifier, ThulirvaService>(
  (ref) => ActiveServiceNotifier(),
);

