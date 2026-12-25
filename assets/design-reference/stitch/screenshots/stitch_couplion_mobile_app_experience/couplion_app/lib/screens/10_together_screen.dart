import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/ambient_glow.dart';
import '../widgets/couplion_card.dart';
import '../widgets/couplion_mark.dart';
import '../widgets/presence_indicators.dart';

class TogetherScreen extends StatelessWidget {
  const TogetherScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.margin,
        vertical: AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Presence Orb Stage
          CouplionCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Positioned(
                  top: -20,
                  child: BreathingGlow(
                    size: 180,
                    color: AppColors.secondaryFixed,
                  ),
                ),
                Column(
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        const CustomPaint(
                          size: Size(160, 100),
                          painter: RingMarkPainter(RingMarkSpec.brand),
                        ),
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: AppColors.surfaceContainerLowest,
                            shape: BoxShape.circle,
                            boxShadow: AppShadows.level2,
                          ),
                          child: const PingDot(
                            size: 14,
                            color: AppColors.primary,
                            haloColor: AppColors.secondary,
                            haloScale: 2.8,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Resonance Chamber',
                      style: AppText.headlineMd.c(AppColors.primary).semi,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Hold both thumbs to feel each other’s simultaneous pulse',
                      textAlign: TextAlign.center,
                      style: AppText.bodySm.c(AppColors.onSurfaceVariant),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Daily Rituals
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text(
              'INTIMATE RITUALS',
              style: AppText.labelSm.c(AppColors.outline).semi.tracking(1.0),
            ),
          ),
          CouplionCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.secondaryFixed,
                    borderRadius: BorderRadius.circular(AppRadius.input),
                  ),
                  child: const Center(
                    child: Icon(Icons.psychology_rounded, color: AppColors.primary, size: 24),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Couple Telepathy Quiz',
                        style: AppText.labelLg.c(AppColors.onSurface).semi,
                      ),
                      Text(
                        'Answer 5 mystery questions about each other',
                        style: AppText.bodySm.c(AppColors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.outline),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          CouplionCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.tertiaryFixed,
                    borderRadius: BorderRadius.circular(AppRadius.input),
                  ),
                  child: const Center(
                    child: Icon(Icons.draw_rounded, color: AppColors.tertiary, size: 24),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Live Canvas Doodle',
                        style: AppText.labelLg.c(AppColors.onSurface).semi,
                      ),
                      Text(
                        'Draw real-time doodles that show up on your lockscreen',
                        style: AppText.bodySm.c(AppColors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.outline),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ),
    );
  }
}
