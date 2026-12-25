import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Tactile card surface per DESIGN.md:
/// - Soft Beige (#F0EBE7) or Pure White (#FFFFFF)
/// - Padding between 1.25rem (20px) and 1.5rem (24px)
/// - 18px continuous corner radius
/// - 1px ghost border: rgba(111, 52, 72, 0.08)
/// - Candlelight ambient drop shadow (Level 1)
class CouplionCard extends StatelessWidget {
  const CouplionCard({
    super.key,
    required this.child,
    this.backgroundColor = AppColors.surfaceContainerLowest,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.borderRadius = AppRadius.card,
    this.onTap,
    this.showBorder = true,
    this.shadows = AppShadows.level1,
  });

  final Widget child;
  final Color backgroundColor;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final VoidCallback? onTap;
  final bool showBorder;
  final List<BoxShadow> shadows;

  @override
  Widget build(BuildContext context) {
    Widget card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(borderRadius),
        border: showBorder ? Border.all(color: AppColors.ghostBorder) : null,
        boxShadow: shadows,
      ),
      child: child,
    );

    if (onTap != null) {
      card = InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(borderRadius),
        child: card,
      );
    }

    return card;
  }
}
