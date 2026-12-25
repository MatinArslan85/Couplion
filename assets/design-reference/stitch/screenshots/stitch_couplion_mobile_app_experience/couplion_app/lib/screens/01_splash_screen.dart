import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/ambient_glow.dart';
import '../widgets/couplion_mark.dart';
import '../widgets/presence_indicators.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.onEnter,
  });

  final VoidCallback onEnter;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..forward();

  late final Animation<double> _fadeHeader = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
  );

  late final Animation<double> _fadeEmblem = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.2, 0.7, curve: Curves.easeOut),
  );

  late final Animation<double> _fadeText = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.4, 0.85, curve: Curves.easeOut),
  );

  late final Animation<double> _fadeButton = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.6, 1.0, curve: Curves.easeOut),
  );

  bool _emblemTapped = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Stack(
        children: [
          // Ambient Radiant Atmospheric Glows
          Positioned(
            top: -60,
            left: size.width / 2 - 160,
            child: const AmbientGlow(
              size: 320,
              color: AppColors.secondaryFixed,
              opacity: 0.45,
            ),
          ),
          Positioned(
            top: size.height * 0.35,
            left: -80,
            child: const AmbientGlow(
              size: 260,
              color: AppColors.primaryFixed,
              opacity: 0.35,
            ),
          ),
          const Positioned(
            bottom: -60,
            right: -40,
            child: AmbientGlow(
              size: 280,
              color: AppColors.secondaryFixed,
              opacity: 0.4,
            ),
          ),

          // Main Content
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.margin,
                vertical: AppSpacing.lg,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Top Calm Breadcrumb
                  FadeTransition(
                    opacity: _fadeHeader,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.secondary,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          'QUIET SPACE',
                          style: AppText.labelSm.c(AppColors.onSurfaceVariant).tracking(1.8),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Center Sanctuary Core
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Tactile Emblem Vessel with Living Pulse
                      FadeTransition(
                        opacity: _fadeEmblem,
                        child: GestureDetector(
                          onTap: () {
                            setState(() => _emblemTapped = true);
                            Future.delayed(const Duration(milliseconds: 350), () {
                              if (mounted) setState(() => _emblemTapped = false);
                            });
                          },
                          child: AnimatedScale(
                            scale: _emblemTapped ? 1.08 : 1.0,
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOutCubic,
                            child: Stack(
                              alignment: Alignment.center,
                              clipBehavior: Clip.none,
                              children: [
                                // Ambient breathing glow ring
                                const BreathingGlow(
                                  size: 150,
                                  color: AppColors.primaryFixed,
                                ),

                                // Monogram Vessel Card
                                Container(
                                  width: 96,
                                  height: 96,
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceContainerLowest,
                                    shape: BoxShape.circle,
                                    boxShadow: AppShadows.level2,
                                    border: Border.all(color: AppColors.ghostBorder),
                                  ),
                                  alignment: Alignment.center,
                                  child: const CouplionMark(
                                    width: 58,
                                    spec: RingMarkSpec.brand,
                                  ),
                                ),

                                // Tactile tiny presence sparkle
                                Positioned(
                                  bottom: 2,
                                  right: 4,
                                  child: Container(
                                    width: 22,
                                    height: 22,
                                    decoration: const BoxDecoration(
                                      color: AppColors.surfaceContainerLowest,
                                      shape: BoxShape.circle,
                                      boxShadow: AppShadows.level1,
                                    ),
                                    child: const Center(
                                      child: PingDot(
                                        size: 8,
                                        color: AppColors.secondary,
                                        haloScale: 2.4,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // Editorial Typography
                      FadeTransition(
                        opacity: _fadeText,
                        child: Column(
                          children: [
                            Text(
                              'Couplion',
                              style: AppText.displayLg.c(AppColors.primary).semi,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  width: 24,
                                  height: 1,
                                  color: AppColors.outlineVariant.withValues(alpha: 0.6),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Text(
                                  'A PRIVATE WORLD FOR TWO',
                                  style: AppText.labelMd
                                      .c(AppColors.onSurfaceVariant)
                                      .tracking(2.4)
                                      .w(FontWeight.w600),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Container(
                                  width: 24,
                                  height: 1,
                                  color: AppColors.outlineVariant.withValues(alpha: 0.6),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // Enter Button
                      FadeTransition(
                        opacity: _fadeButton,
                        child: InkWell(
                          onTap: widget.onEnter,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(AppRadius.full),
                              border: Border.all(color: AppColors.ghostBorder),
                              boxShadow: AppShadows.level1,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Enter Sanctuary',
                                  style: AppText.labelLg.c(AppColors.primary),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 16,
                                  color: AppColors.primary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Bottom Privacy Promise
                  FadeTransition(
                    opacity: _fadeButton,
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainerLow.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(AppRadius.full),
                            border: Border.all(color: AppColors.ghostBorder),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.lock_rounded,
                                size: 14,
                                color: AppColors.secondary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Secured & Encrypted for Two',
                                style: AppText.labelSm.c(AppColors.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'END-TO-END SANCTUARY • NO ADS • PRIVATE',
                          style: AppText.labelSm
                              .c(AppColors.outline.withValues(alpha: 0.75))
                              .copyWith(fontSize: 10, letterSpacing: 1.2),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
