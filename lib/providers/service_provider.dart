import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/storage/storage_service.dart';

enum ThulirvaService {
  dailyEssentials,
  meatSeafood,
}

extension ThulirvaServiceX on ThulirvaService {
  bool get isKc => this == ThulirvaService.meatSeafood;

  String get apiValue =>
      isKc ? 'meat_seafood' : 'daily_essentials';

  String get title =>
      isKc ? 'Kari & Catch' : 'Thulirva';

  String get subtitle => isKc
      ? 'Meat & Seafood • Pre-Order'
      : 'Dairy & Agro Essentials';

  String get logoAsset => isKc
      ? 'assets/images/meat_seafood_logo.png'
      : 'assets/images/logo.png';

  // Exact unified dual-service brand palettes
  Color get primaryColor => isKc ? const Color(0xFF111111) : const Color(0xFF174F38);
  Color get darkColor => isKc ? const Color(0xFF080808) : const Color(0xFF103B2B);
  Color get accentColor => isKc ? const Color(0xFFD6AD45) : const Color(0xFFD6B45C);
  Color get canvasColor => isKc ? const Color(0xFFF8F5EC) : const Color(0xFFF7F6EB);
  Color get cardColor => Colors.white;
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

