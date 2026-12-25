import 'package:flutter/material.dart';

/// 8pt-grid spacing tokens (DESIGN.md › spacing).
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double gutter = 16;
  static const double margin = 20;
}

/// Corner radii (DESIGN.md › Shapes).
abstract final class AppRadius {
  static const double sm = 4;
  static const double base = 8;
  static const double input = 12;
  static const double button = 14;
  static const double lg = 16;
  static const double card = 18;
  static const double xl = 24;
  static const double full = 9999;

  static BorderRadius circular(double r) => BorderRadius.circular(r);
}

/// Candle-light ambient shadows tinted with Deep Burgundy (#6F3448).
abstract final class AppShadows {
  static const level1 = [
    BoxShadow(color: Color(0x0A6F3448), offset: Offset(0, 2), blurRadius: 8, spreadRadius: -2),
    BoxShadow(color: Color(0x056F3448), offset: Offset(0, 1), blurRadius: 3),
  ];

  static const level2 = [
    BoxShadow(color: Color(0x126F3448), offset: Offset(0, 8), blurRadius: 24, spreadRadius: -4),
    BoxShadow(color: Color(0x086F3448), offset: Offset(0, 2), blurRadius: 6, spreadRadius: -1),
  ];

  static const level3 = [
    BoxShadow(color: Color(0x1F6F3448), offset: Offset(0, 16), blurRadius: 40, spreadRadius: -8),
    BoxShadow(color: Color(0x0A6F3448), offset: Offset(0, 4), blurRadius: 12, spreadRadius: -2),
  ];

  /// Warm glow under primary buttons / sent bubbles.
  static const primaryGlow = [
    BoxShadow(color: Color(0x2E6F3448), offset: Offset(0, 4), blurRadius: 16, spreadRadius: -2),
  ];

  /// Focus halo ring: `0 0 0 3px rgba(111, 52, 72, 0.08)`.
  static const focusHalo = [
    BoxShadow(color: Color(0x146F3448), spreadRadius: 3),
  ];
}

abstract final class AppDurations {
  static const fast = Duration(milliseconds: 200);
  static const medium = Duration(milliseconds: 350);
  static const slow = Duration(milliseconds: 700);
  static const breathe = Duration(seconds: 3);
}
