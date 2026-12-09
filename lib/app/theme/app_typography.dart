import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Typography scale built around Google Sans (or user-selected font) with tabular numerals.
abstract final class AppTypography {
  static String? _fontFamily = 'GoogleSans';

  static String? get fontFamily => _fontFamily;

  static void setFontFamily(String? value) {
    _fontFamily = value;
  }

  static String? resolveFontFamily(String token) {
    final trimmed = token.trim();
    if (trimmed.isEmpty || trimmed == 'system') return null;
    return trimmed;
  }

  static TextStyle tabular(TextStyle base) => base.copyWith(
        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      );

  static TextStyle screenTitle(AppColors c) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 23,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.5,
        height: 1.22,
        color: c.textPrimary,
      );

  static TextStyle sectionTitle(AppColors c) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.0,
        height: 1.3,
        color: c.textSecondary,
      );

  static TextStyle bodyDesktop(AppColors c) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: c.textPrimary,
      );

  static TextStyle bodyMobile(AppColors c) => TextStyle(
        fontFamily: fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: c.textPrimary,
      );

  static TextStyle meta(AppColors c) => tabular(
        TextStyle(
          fontFamily: fontFamily,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          height: 1.3,
          color: c.textSecondary,
        ),
      );

  static TextTheme buildTextTheme(AppColors c) => TextTheme(
        headlineMedium: screenTitle(c),
        titleMedium: TextStyle(
          fontFamily: fontFamily,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: c.textPrimary,
        ),
        titleSmall: sectionTitle(c),
        bodyLarge: bodyMobile(c),
        bodyMedium: bodyDesktop(c),
        bodySmall: meta(c),
        labelMedium: meta(c),
      );
}
