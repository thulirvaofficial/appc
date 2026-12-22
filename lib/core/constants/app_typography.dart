import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTypography {
  static List<String> get _fallback => [
        GoogleFonts.notoSansTamil().fontFamily ?? 'Noto Sans Tamil',
      ];

  static TextStyle _jakarta({
    required double fontSize,
    required FontWeight fontWeight,
    required Color color,
    double? letterSpacing,
    double? height,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    ).copyWith(fontFamilyFallback: _fallback);
  }

  // Headlines - Plus Jakarta Sans (with Noto Sans Tamil fallback)
  static TextStyle displayLarge = _jakarta(
    fontSize: 32,
    fontWeight: FontWeight.w800,
    color: AppColors.forestGreen,
    letterSpacing: -0.5,
  );

  static TextStyle displayMedium = _jakarta(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.forestGreen,
    letterSpacing: -0.3,
  );

  static TextStyle displaySmall = _jakarta(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.forestGreen,
    letterSpacing: -0.2,
  );

  // Body & Titles - Plus Jakarta Sans
  static TextStyle titleLarge = _jakarta(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.textDark,
    letterSpacing: -0.2,
  );

  static TextStyle titleMedium = _jakarta(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.textDark,
  );

  static TextStyle titleSmall = _jakarta(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.textDark,
  );

  static TextStyle bodyLarge = _jakarta(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: AppColors.textMid,
  );

  static TextStyle bodyMedium = _jakarta(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textMid,
  );

  static TextStyle bodySmall = _jakarta(
    fontSize: 12.5,
    fontWeight: FontWeight.w600,
    color: AppColors.textLight,
  );

  static TextStyle button = _jakarta(
    fontSize: 15.5,
    fontWeight: FontWeight.w700,
    color: Colors.white,
    letterSpacing: 0.2,
  );

  static TextStyle price = _jakarta(
    fontSize: 17,
    fontWeight: FontWeight.w800,
    color: AppColors.forestGreen,
  );
}

