import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTypography {
  static List<String> get _fallback => [
        GoogleFonts.notoSansTamil().fontFamily ?? 'Noto Sans Tamil',
      ];

  static TextStyle _manrope({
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

  // Headlines - Manrope (with Noto Sans Tamil fallback)
  static TextStyle displayLarge = _manrope(
    fontSize: 32,
    fontWeight: FontWeight.w800,
    color: AppColors.forestGreen,
    letterSpacing: -0.5,
  );

  static TextStyle displayMedium = _manrope(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.forestGreen,
    letterSpacing: -0.3,
  );

  static TextStyle displaySmall = _manrope(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.forestGreen,
    letterSpacing: -0.2,
  );

  // Body & Titles - Manrope
  static TextStyle titleLarge = _manrope(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.textDark,
    letterSpacing: -0.2,
  );

  static TextStyle titleMedium = _manrope(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: AppColors.textDark,
  );

  static TextStyle titleSmall = _manrope(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: AppColors.textDark,
  );

  static TextStyle bodyLarge = _manrope(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: AppColors.textMid,
  );

  static TextStyle bodyMedium = _manrope(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textMid,
  );

  static TextStyle bodySmall = _manrope(
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    color: AppColors.textLight,
  );

  static TextStyle button = _manrope(
    fontSize: 15.5,
    fontWeight: FontWeight.w600,
    color: Colors.white,
    letterSpacing: 0.2,
  );

  static TextStyle price = _manrope(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: AppColors.forestGreen,
  );
}

