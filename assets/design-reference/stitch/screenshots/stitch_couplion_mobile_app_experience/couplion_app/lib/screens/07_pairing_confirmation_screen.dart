import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/ambient_glow.dart';
import '../widgets/couplion_button.dart';
import '../widgets/couplion_mark.dart';
import '../widgets/presence_indicators.dart';

class PairingConfirmationScreen extends StatelessWidget {
  const PairingConfirmationScreen({
    super.key,
    required this.onEnterSanctuary,
  });

  final VoidCallback onEnterSanctuary;

  @override
  Widget build(BuildContext context) {
    const markSpec = RingMarkSpec(
      viewBox: Size(200, 130),
      cy: 65,
      radius: 44,
      stroke: 8,
      leftCx: 78,
      rightCx: 122,
      mandorlaTop: 36,
      mandorlaBottom: 94,
      mandorlaHalfWidth: 10,
      dotTopY: 35,
      dotBottomY: 95,
      dotRadius: 3.5,
      leftColor: AppColors.primaryContainer,
      rightColor: AppColors.primaryContainer,
      leftOpacity: 0.85,
      rightOpacity: 0.85,
      mandorlaColor: AppColors.softGold,
      mandorlaOpacity: 0.9,
    );

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.margin,
            vertical: AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Status Badge
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryFixed.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    boxShadow: AppShadows.level1,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const PulseDot(size: 8, color: AppColors.primary),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        'CONNECTION ESTABLISHED',
                        style: AppText.labelSm
                            .c(AppColors.onSecondaryFixed)
                            .semi
                            .tracking(1.0),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Interlocking Avatars & Sacred Rings Hero Stage
              SizedBox(
                height: 180,
                child: Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    // Ambient glow
                    const AmbientGlow(
                      size: 220,
                      color: AppColors.secondaryFixed,
                      opacity: 0.4,
                    ),

                    // Central Sacred Rings
                    const CustomPaint(
                      size: Size(220, 130),
                      painter: RingMarkPainter(markSpec),
                    ),

                    // Partner Left: Elena
                    Positioned(
                      left: MediaQuery.of(context).size.width / 2 - 96,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            alignment: Alignment.bottomCenter,
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 78,
                                height: 78,
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppColors.surfaceContainerLowest,
                                  boxShadow: AppShadows.level2,
                                  border: Border.all(color: AppColors.ghostBorder),
                                ),
                                child: ClipOval(
                                  child: Image.asset(
                                    'assets/images/elena.jpg',
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: -8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(AppRadius.full),
                                    boxShadow: AppShadows.level1,
                                  ),
                                  child: Text(
                                    'Elena',
                                    style: AppText.labelSm.c(AppColors.onPrimary).semi,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Partner Right: Liam
                    Positioned(
                      right: MediaQuery.of(context).size.width / 2 - 96,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            alignment: Alignment.bottomCenter,
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                width: 78,
                                height: 78,
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppColors.surfaceContainerLowest,
                                  boxShadow: AppShadows.level2,
                                  border: Border.all(color: AppColors.ghostBorder),
                                ),
                                child: ClipOval(
                                  child: Image.asset(
                                    'assets/images/liam.jpg',
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: -8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(AppRadius.full),
                                    boxShadow: AppShadows.level1,
                                  ),
                                  child: Text(
                                    'Liam',
                                    style: AppText.labelSm.c(AppColors.onPrimary).semi,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              Text(
                'You’re connected.',
                textAlign: TextAlign.center,
                style: AppText.displayLgMobile.c(AppColors.onSurface).semi,
              ),
              const SizedBox(height: 4),
              Text(
                'Your private world starts here. Everything you share stays strictly between the two of you.',
                textAlign: TextAlign.center,
                style: AppText.bodyMd.c(AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Sanctuary Detail Card
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.input),
                  border: Border.all(color: AppColors.ghostBorder),
                  boxShadow: AppShadows.level1,
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.favorite_rounded,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Text(
                              'Private Sanctuary',
                              style: AppText.labelLg.c(AppColors.onSurface),
                            ),
                          ],
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainer,
                            borderRadius: BorderRadius.circular(AppRadius.base),
                          ),
                          child: Text(
                            '#CPL-892',
                            style: AppText.labelSm
                                .c(AppColors.onSurfaceVariant)
                                .tracking(1.0)
                                .semi,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    const Divider(color: AppColors.ghostBorder, height: 1),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.lock_rounded,
                              size: 16,
                              color: AppColors.secondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'End-to-end encrypted',
                              style: AppText.bodySm.c(AppColors.onSurfaceVariant),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            const Icon(
                              Icons.calendar_today_rounded,
                              size: 15,
                              color: AppColors.secondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Day 1 together',
                              style: AppText.bodySm.c(AppColors.primary).semi,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),

              // First Ritual Ready Card
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(AppRadius.input),
                  border: Border.all(color: AppColors.ghostBorder),
                  boxShadow: AppShadows.level1,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: AppColors.secondaryFixed,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.auto_awesome_rounded,
                          color: AppColors.onSecondaryFixed,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'First ritual ready',
                            style: AppText.labelLg.c(AppColors.onSurface),
                          ),
                          Text(
                            'Daily question unlocked for today',
                            style: AppText.bodySm.c(AppColors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.outline,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Enter World CTA Button
              CouplionButton(
                label: 'Enter Your World',
                trailingIcon: Icons.arrow_forward_rounded,
                onPressed: onEnterSanctuary,
                height: 52,
                radius: AppRadius.input,
              ),
              const SizedBox(height: AppSpacing.xs),

              Text(
                'Only both keys can decrypt shared memories',
                textAlign: TextAlign.center,
                style: AppText.labelSm.c(AppColors.onSurfaceVariant.withValues(alpha: 0.75)),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      ),
    );
  }
}
