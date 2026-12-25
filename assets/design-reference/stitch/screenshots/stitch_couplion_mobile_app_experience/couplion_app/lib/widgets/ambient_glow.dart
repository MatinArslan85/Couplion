import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Soft, blurred atmospheric glow (radial gradient that fades to nothing).
class AmbientGlow extends StatelessWidget {
  const AmbientGlow({super.key, required this.size, required this.color, this.opacity = 0.4});

  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: opacity),
              color.withValues(alpha: opacity * 0.5),
              color.withValues(alpha: 0),
            ],
            stops: const [0, 0.45, 1],
          ),
        ),
      ),
    );
  }
}

/// A glow that gently "breathes" on a 3-second loop (Presence Orb motion).
class BreathingGlow extends StatefulWidget {
  const BreathingGlow({super.key, required this.size, this.color = AppColors.secondaryContainer});

  final double size;
  final Color color;

  @override
  State<BreathingGlow> createState() => _BreathingGlowState();
}

class _BreathingGlowState extends State<BreathingGlow> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: AppDurations.breathe)..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_c.value);
        return Transform.scale(
          scale: 0.92 + 0.12 * t,
          child: AmbientGlow(size: widget.size, color: widget.color, opacity: 0.35 + 0.25 * t),
        );
      },
    );
  }
}
