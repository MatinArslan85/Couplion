import 'package:flutter/material.dart';

/// Couplion colour tokens — mirrors `couplion_design_system/DESIGN.md`.
abstract final class AppColors {
  // ── Material-style tonal tokens ──────────────────────────────────────────
  static const surface = Color(0xFFFBF9F7);
  static const surfaceDim = Color(0xFFDBDAD8);
  static const surfaceBright = Color(0xFFFBF9F7);
  static const surfaceContainerLowest = Color(0xFFFFFFFF);
  static const surfaceContainerLow = Color(0xFFF5F3F1);
  static const surfaceContainer = Color(0xFFEFEDEC);
  static const surfaceContainerHigh = Color(0xFFEAE8E6);
  static const surfaceContainerHighest = Color(0xFFE4E2E0);
  static const surfaceVariant = Color(0xFFE4E2E0);
  static const onSurface = Color(0xFF1B1C1B);
  static const onSurfaceVariant = Color(0xFF524346);
  static const inverseSurface = Color(0xFF30302F);
  static const inverseOnSurface = Color(0xFFF2F0EE);
  static const outline = Color(0xFF847376);
  static const outlineVariant = Color(0xFFD6C1C5);
  static const surfaceTint = Color(0xFF8A4B5F);

  static const primary = Color(0xFF541E32);
  static const onPrimary = Color(0xFFFFFFFF);
  static const primaryContainer = Color(0xFF6F3448);
  static const onPrimaryContainer = Color(0xFFEE9FB6);
  static const inversePrimary = Color(0xFFFFB1C7);

  static const secondary = Color(0xFF874D5C);
  static const onSecondary = Color(0xFFFFFFFF);
  static const secondaryContainer = Color(0xFFFFB5C6);
  static const onSecondaryContainer = Color(0xFF7B4352);

  static const tertiary = Color(0xFF293328);
  static const onTertiary = Color(0xFFFFFFFF);
  static const tertiaryContainer = Color(0xFF3F4A3D);
  static const onTertiaryContainer = Color(0xFFADB9A9);

  static const error = Color(0xFFBA1A1A);
  static const onError = Color(0xFFFFFFFF);
  static const errorContainer = Color(0xFFFFDAD6);
  static const onErrorContainer = Color(0xFF93000A);

  static const primaryFixed = Color(0xFFFFD9E2);
  static const primaryFixedDim = Color(0xFFFFB1C7);
  static const onPrimaryFixed = Color(0xFF39081C);
  static const onPrimaryFixedVariant = Color(0xFF6F3448);
  static const secondaryFixed = Color(0xFFFFD9E0);
  static const secondaryFixedDim = Color(0xFFFCB3C4);
  static const onSecondaryFixed = Color(0xFF370B1A);
  static const onSecondaryFixedVariant = Color(0xFF6B3645);
  static const tertiaryFixed = Color(0xFFDAE6D5);
  static const tertiaryFixedDim = Color(0xFFBECAB9);
  static const onTertiaryFixed = Color(0xFF141E13);
  static const onTertiaryFixedVariant = Color(0xFF3F4A3D);

  static const background = Color(0xFFFBF9F7);
  static const onBackground = Color(0xFF1B1C1B);

  // ── Named brand accents (DESIGN.md › Colors) ─────────────────────────────
  static const deepBurgundy = Color(0xFF6F3448);
  static const mutedRose = Color(0xFFB97888);
  static const softBlush = Color(0xFFF5E9EC);
  static const warmIvory = Color(0xFFFAF8F6);
  static const softBeige = Color(0xFFF0EBE7);
  static const charcoal = Color(0xFF252326);
  static const warmGray = Color(0xFFA39B98);
  static const mutedSage = Color(0xFF9EAA9A);
  static const softGold = Color(0xFFC8AA79);

  /// `1px solid rgba(111, 52, 72, 0.08)` ghost border.
  static const ghostBorder = Color(0x146F3448);

  /// Inactive input border `rgba(111, 52, 72, 0.12)`.
  static const inputBorder = Color(0x1F6F3448);
}
