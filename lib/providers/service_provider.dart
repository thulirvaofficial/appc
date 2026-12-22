import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/storage/storage_service.dart';

enum ThulirvaService {
  dailyEssentials,
  meatSeafood,
}

extension ThulirvaServiceX on ThulirvaService {
  String get apiValue =>
      this == ThulirvaService.meatSeafood ? 'meat_seafood' : 'daily_essentials';

  String get title =>
      this == ThulirvaService.meatSeafood ? 'Meat & Seafood' : 'Daily Essentials';

  String get subtitle => this == ThulirvaService.meatSeafood
      ? 'Fresh Cuts • Pre-Order'
      : 'Milk, Eggs & Groceries';

  String get logoAsset => this == ThulirvaService.meatSeafood
      ? 'assets/images/meat_seafood_logo.png'
      : 'assets/images/logo.png';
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

