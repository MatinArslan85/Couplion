import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Wraps any child with a soft press-to-shrink micro-interaction.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.98,
    this.haptic = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final bool haptic;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _set(true) : null,
      onTapUp: enabled ? (_) => _set(false) : null,
      onTapCancel: enabled ? () => _set(false) : null,
      onTap: enabled
          ? () {
              if (widget.haptic) HapticFeedback.lightImpact();
              widget.onTap!();
            }
          : null,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

enum CouplionButtonVariant { primary, secondary, ghost, dark, light, soft }

/// Couplion button family (DESIGN.md › Buttons & Interactive Controls).
class CouplionButton extends StatelessWidget {
  const CouplionButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = CouplionButtonVariant.primary,
    this.trailingIcon,
    this.leadingIcon,
    this.leading,
    this.height = 48,
    this.expand = true,
    this.loading = false,
    this.labelStyle,
    this.radius = AppRadius.button,
  });

  final String label;
  final VoidCallback? onPressed;
  final CouplionButtonVariant variant;
  final IconData? trailingIcon;
  final IconData? leadingIcon;
  final Widget? leading;
  final double height;
  final bool expand;
  final bool loading;
  final TextStyle? labelStyle;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border, shadow) = switch (variant) {
      CouplionButtonVariant.primary => (AppColors.primary, AppColors.onPrimary, null, AppShadows.primaryGlow),
      CouplionButtonVariant.secondary => (
          AppColors.softBlush,
          AppColors.primary,
          AppColors.ghostBorder,
          const <BoxShadow>[]
        ),
      CouplionButtonVariant.soft => (
          AppColors.secondaryFixed.withValues(alpha: 0.5),
          AppColors.primary,
          null,
          const <BoxShadow>[]
        ),
      CouplionButtonVariant.ghost => (Colors.transparent, AppColors.secondary, null, const <BoxShadow>[]),
      CouplionButtonVariant.dark => (AppColors.inverseSurface, AppColors.surface, null, AppShadows.level1),
      CouplionButtonVariant.light => (
          AppColors.surfaceContainerLowest,
          AppColors.onSurface,
          AppColors.ghostBorder,
          AppShadows.level1
        ),
    };

    final iconSize = height >= 56 ? 20.0 : 18.0;
    final textStyle = labelStyle ?? AppText.labelLg.c(fg);

    final content = AnimatedSwitcher(
      duration: AppDurations.fast,
      child: loading
          ? SizedBox(
              key: const ValueKey('loading'),
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: fg),
            )
          : Row(
              key: ValueKey(label),
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 12)],
                if (leadingIcon != null) ...[
                  Icon(leadingIcon, size: iconSize, color: fg),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(label, style: textStyle, overflow: TextOverflow.ellipsis),
                ),
                if (trailingIcon != null) ...[
                  const SizedBox(width: 8),
                  Icon(trailingIcon, size: iconSize, color: fg),
                ],
              ],
            ),
    );

    final button = AnimatedContainer(
      duration: AppDurations.fast,
      height: height,
      width: expand ? double.infinity : null,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        color: onPressed == null && variant == CouplionButtonVariant.primary
            ? bg.withValues(alpha: 0.85)
            : bg,
        borderRadius: BorderRadius.circular(radius),
        border: border != null ? Border.all(color: border) : null,
        boxShadow: shadow,
      ),
      alignment: Alignment.center,
      child: content,
    );

    return Semantics(
      button: true,
      label: label,
      child: PressableScale(onTap: loading ? null : onPressed, scale: 0.985, child: button),
    );
  }
}

/// Round icon button used in headers / toolbars.
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 36,
    this.iconSize = 20,
    this.background = AppColors.surfaceContainer,
    this.foreground = AppColors.onSurfaceVariant,
    this.badge = false,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final Color background;
  final Color foreground;
  final bool badge;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final btn = PressableScale(
      onTap: onTap,
      scale: 0.9,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: background, shape: BoxShape.circle),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(icon, size: iconSize, color: foreground),
            if (badge)
              Positioned(
                top: size * 0.18,
                right: size * 0.18,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: AppColors.secondary,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.surface, width: 1.5),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    return tooltip == null ? btn : Tooltip(message: tooltip!, child: btn);
  }
}
