import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Geometry + colour description of the Couplion "interlocking rings" mark.
///
/// Coordinates are expressed in the [viewBox] space (like the SVGs in the
/// design references) and scaled uniformly when painted.
@immutable
class RingMarkSpec {
  const RingMarkSpec({
    required this.viewBox,
    required this.cy,
    required this.radius,
    required this.stroke,
    required this.leftCx,
    required this.rightCx,
    required this.mandorlaTop,
    required this.mandorlaBottom,
    required this.mandorlaHalfWidth,
    required this.dotTopY,
    required this.dotBottomY,
    required this.dotRadius,
    this.leftColor = AppColors.deepBurgundy,
    this.rightColor = AppColors.deepBurgundy,
    this.leftOpacity = 0.88,
    this.rightOpacity = 0.88,
    this.rightDashed = false,
    this.mandorlaColor = AppColors.softGold,
    this.mandorlaOpacity = 0.9,
    this.dotColor = AppColors.primary,
    this.groundShadow = false,
  });

  final Size viewBox;
  final double cy;
  final double radius;
  final double stroke;
  final double leftCx;
  final double rightCx;
  final double mandorlaTop;
  final double mandorlaBottom;
  final double mandorlaHalfWidth;
  final double dotTopY;
  final double dotBottomY;
  final double dotRadius;
  final Color leftColor;
  final Color rightColor;
  final double leftOpacity;
  final double rightOpacity;
  final bool rightDashed;
  final Color mandorlaColor;
  final double mandorlaOpacity;
  final Color dotColor;
  final bool groundShadow;

  /// Compact brand mark (login / sign-up headers).
  static const brand = RingMarkSpec(
    viewBox: Size(160, 120),
    cy: 60,
    radius: 42,
    stroke: 11,
    leftCx: 62,
    rightCx: 98,
    mandorlaTop: 27,
    mandorlaBottom: 93,
    mandorlaHalfWidth: 6,
    dotTopY: 38,
    dotBottomY: 82,
    dotRadius: 3.5,
  );

  /// Softer rose variant used on the sign-up screen.
  static const rose = RingMarkSpec(
    viewBox: Size(100, 100),
    cy: 50,
    radius: 26,
    stroke: 6,
    leftCx: 40,
    rightCx: 60,
    mandorlaTop: 32.5,
    mandorlaBottom: 67.5,
    mandorlaHalfWidth: 6,
    dotTopY: 30,
    dotBottomY: 70,
    dotRadius: 3.2,
    leftColor: AppColors.secondary,
    rightColor: AppColors.secondary,
    leftOpacity: 0.9,
    rightOpacity: 0.9,
  );

  /// Large hero illustration used during onboarding (step 1 of 3).
  static const onboarding = RingMarkSpec(
    viewBox: Size(240, 240),
    cy: 112,
    radius: 54,
    stroke: 12,
    leftCx: 95,
    rightCx: 145,
    mandorlaTop: 72,
    mandorlaBottom: 152,
    mandorlaHalfWidth: 16,
    dotTopY: 80,
    dotBottomY: 144,
    dotRadius: 5,
    leftColor: AppColors.secondary,
    rightColor: AppColors.primary,
    leftOpacity: 0.9,
    rightOpacity: 0.9,
    mandorlaOpacity: 0.75,
    dotColor: AppColors.onPrimaryFixed,
    groundShadow: true,
  );

  RingMarkSpec copyWith({
    double? leftCx,
    double? rightCx,
    Color? mandorlaColor,
    double? mandorlaOpacity,
    double? dotRadius,
    Color? leftColor,
    Color? rightColor,
    double? leftOpacity,
    double? rightOpacity,
    bool? rightDashed,
  }) {
    return RingMarkSpec(
      viewBox: viewBox,
      cy: cy,
      radius: radius,
      stroke: stroke,
      leftCx: leftCx ?? this.leftCx,
      rightCx: rightCx ?? this.rightCx,
      mandorlaTop: mandorlaTop,
      mandorlaBottom: mandorlaBottom,
      mandorlaHalfWidth: mandorlaHalfWidth,
      dotTopY: dotTopY,
      dotBottomY: dotBottomY,
      dotRadius: dotRadius ?? this.dotRadius,
      leftColor: leftColor ?? this.leftColor,
      rightColor: rightColor ?? this.rightColor,
      leftOpacity: leftOpacity ?? this.leftOpacity,
      rightOpacity: rightOpacity ?? this.rightOpacity,
      rightDashed: rightDashed ?? this.rightDashed,
      mandorlaColor: mandorlaColor ?? this.mandorlaColor,
      mandorlaOpacity: mandorlaOpacity ?? this.mandorlaOpacity,
      dotColor: dotColor,
      groundShadow: groundShadow,
    );
  }

  static RingMarkSpec lerp(RingMarkSpec a, RingMarkSpec b, double t) {
    double l(double x, double y) => lerpDouble(x, y, t)!;
    return RingMarkSpec(
      viewBox: b.viewBox,
      cy: l(a.cy, b.cy),
      radius: l(a.radius, b.radius),
      stroke: l(a.stroke, b.stroke),
      leftCx: l(a.leftCx, b.leftCx),
      rightCx: l(a.rightCx, b.rightCx),
      mandorlaTop: l(a.mandorlaTop, b.mandorlaTop),
      mandorlaBottom: l(a.mandorlaBottom, b.mandorlaBottom),
      mandorlaHalfWidth: l(a.mandorlaHalfWidth, b.mandorlaHalfWidth),
      dotTopY: l(a.dotTopY, b.dotTopY),
      dotBottomY: l(a.dotBottomY, b.dotBottomY),
      dotRadius: l(a.dotRadius, b.dotRadius),
      leftColor: Color.lerp(a.leftColor, b.leftColor, t)!,
      rightColor: Color.lerp(a.rightColor, b.rightColor, t)!,
      leftOpacity: l(a.leftOpacity, b.leftOpacity),
      rightOpacity: l(a.rightOpacity, b.rightOpacity),
      rightDashed: t < 0.5 ? a.rightDashed : b.rightDashed,
      mandorlaColor: Color.lerp(a.mandorlaColor, b.mandorlaColor, t)!,
      mandorlaOpacity: l(a.mandorlaOpacity, b.mandorlaOpacity),
      dotColor: Color.lerp(a.dotColor, b.dotColor, t)!,
      groundShadow: b.groundShadow,
    );
  }
}

class RingMarkTween extends Tween<RingMarkSpec> {
  RingMarkTween({super.begin, super.end});

  @override
  RingMarkSpec lerp(double t) => RingMarkSpec.lerp(begin!, end!, t);
}

/// Static Couplion mark.
class CouplionMark extends StatelessWidget {
  const CouplionMark({super.key, this.width = 80, this.spec = RingMarkSpec.brand});

  final double width;
  final RingMarkSpec spec;

  @override
  Widget build(BuildContext context) {
    final height = width * spec.viewBox.height / spec.viewBox.width;
    return CustomPaint(size: Size(width, height), painter: RingMarkPainter(spec));
  }
}

/// Couplion mark that smoothly morphs whenever [spec] changes.
class AnimatedCouplionMark extends StatelessWidget {
  const AnimatedCouplionMark({
    super.key,
    required this.spec,
    this.width = 224,
    this.duration = AppDurations.slow,
  });

  final RingMarkSpec spec;
  final double width;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final height = width * spec.viewBox.height / spec.viewBox.width;
    return TweenAnimationBuilder<RingMarkSpec>(
      tween: RingMarkTween(begin: spec, end: spec),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, value, _) =>
          CustomPaint(size: Size(width, height), painter: RingMarkPainter(value)),
    );
  }
}

class RingMarkPainter extends CustomPainter {
  const RingMarkPainter(this.spec);

  final RingMarkSpec spec;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width / spec.viewBox.width, size.height / spec.viewBox.height);
    final dx = (size.width - spec.viewBox.width * s) / 2;
    final dy = (size.height - spec.viewBox.height * s) / 2;
    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(s);

    final centerX = (spec.leftCx + spec.rightCx) / 2;

    if (spec.groundShadow) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(spec.viewBox.width / 2, spec.cy + spec.radius + 38),
          width: 152,
          height: 24,
        ),
        Paint()..color = AppColors.primary.withValues(alpha: 0.06),
      );
    }

    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = spec.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(
      Offset(spec.leftCx, spec.cy),
      spec.radius,
      ringPaint..color = spec.leftColor.withValues(alpha: spec.leftOpacity),
    );

    ringPaint.color = spec.rightColor.withValues(alpha: spec.rightOpacity);
    if (spec.rightDashed) {
      _dashedCircle(canvas, Offset(spec.rightCx, spec.cy), spec.radius, ringPaint);
    } else {
      canvas.drawCircle(Offset(spec.rightCx, spec.cy), spec.radius, ringPaint);
    }

    // Vesica / mandorla core.
    final t = spec.mandorlaTop;
    final b = spec.mandorlaBottom;
    final h = b - t;
    final m = (t + b) / 2;
    final hw = spec.mandorlaHalfWidth;
    final path = Path()
      ..moveTo(centerX, t)
      ..cubicTo(centerX + hw * .625, t + h * .15, centerX + hw, m - h * .175, centerX + hw, m)
      ..cubicTo(centerX + hw, m + h * .175, centerX + hw * .625, b - h * .15, centerX, b)
      ..cubicTo(centerX - hw * .625, b - h * .15, centerX - hw, m + h * .175, centerX - hw, m)
      ..cubicTo(centerX - hw, m - h * .175, centerX - hw * .625, t + h * .15, centerX, t)
      ..close();
    canvas.drawPath(
      path,
      Paint()..color = spec.mandorlaColor.withValues(alpha: spec.mandorlaOpacity),
    );

    final dotPaint = Paint()..color = spec.dotColor;
    canvas.drawCircle(Offset(centerX, spec.dotTopY), spec.dotRadius, dotPaint);
    canvas.drawCircle(Offset(centerX, spec.dotBottomY), spec.dotRadius, dotPaint);

    canvas.restore();
  }

  void _dashedCircle(Canvas canvas, Offset c, double r, Paint paint) {
    const dash = 7.0;
    const gap = 5.0;
    final circumference = 2 * math.pi * r;
    final count = (circumference / (dash + gap)).floor();
    final step = 2 * math.pi / count;
    final sweep = step * dash / (dash + gap);
    final rect = Rect.fromCircle(center: c, radius: r);
    final p = Paint()
      ..color = paint.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = paint.strokeWidth
      ..strokeCap = StrokeCap.butt;
    for (var i = 0; i < count; i++) {
      canvas.drawArc(rect, i * step, sweep, false, p);
    }
  }

  @override
  bool shouldRepaint(covariant RingMarkPainter old) => true;
}
