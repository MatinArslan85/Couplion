import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Manrope type scale from DESIGN.md.
/// Letter-spacing values are converted from `em` to logical pixels.
abstract final class AppText {
  static TextStyle _m(double size, FontWeight weight, double lineHeight, double em) {
    return GoogleFonts.manrope(
      fontSize: size,
      fontWeight: weight,
      height: lineHeight / size,
      letterSpacing: size * em,
      color: AppColors.onSurface,
    );
  }

  static final displayLg = _m(40, FontWeight.w600, 48, -0.02);
  static final displayLgMobile = _m(32, FontWeight.w600, 40, -0.02);
  static final headlineLg = _m(28, FontWeight.w600, 36, -0.015);
  static final headlineMd = _m(22, FontWeight.w600, 30, -0.01);
  static final headlineSm = _m(18, FontWeight.w600, 26, -0.005);
  static final bodyLg = _m(17, FontWeight.w400, 26, -0.005);
  static final bodyMd = _m(15, FontWeight.w400, 22, 0);
  static final bodySm = _m(13, FontWeight.w400, 18, 0.005);
  static final labelLg = _m(14, FontWeight.w600, 20, 0.01);
  static final labelMd = _m(12, FontWeight.w500, 16, 0.02);
  static final labelSm = _m(11, FontWeight.w500, 14, 0.03);

  static TextTheme get textTheme => TextTheme(
        displayLarge: displayLg,
        displayMedium: displayLgMobile,
        headlineLarge: headlineLg,
        headlineMedium: headlineMd,
        headlineSmall: headlineSm,
        titleLarge: headlineSm,
        titleMedium: labelLg,
        bodyLarge: bodyLg,
        bodyMedium: bodyMd,
        bodySmall: bodySm,
        labelLarge: labelLg,
        labelMedium: labelMd,
        labelSmall: labelSm,
      );
}

extension TextStyleX on TextStyle {
  TextStyle c(Color color) => copyWith(color: color);
  TextStyle w(FontWeight weight) => copyWith(fontWeight: weight);
  TextStyle get semi => copyWith(fontWeight: FontWeight.w600);
  TextStyle get bold => copyWith(fontWeight: FontWeight.w700);
  TextStyle get italic => copyWith(fontStyle: FontStyle.italic);
  TextStyle tracking(double px) => copyWith(letterSpacing: px);
}
