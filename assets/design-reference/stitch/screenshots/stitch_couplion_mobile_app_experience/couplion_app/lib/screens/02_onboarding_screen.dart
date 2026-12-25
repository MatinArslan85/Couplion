import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/ambient_glow.dart';
import '../widgets/couplion_button.dart';
import '../widgets/couplion_card.dart';
import '../widgets/couplion_mark.dart';
import '../widgets/presence_indicators.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.onFinish,
    required this.onSkip,
  });

  final VoidCallback onFinish;
  final VoidCallback onSkip;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _currentStep = 0;

  static const _slides = [
    (
      title: "Your own little world.",
      desc: "A private sanctuary where your shared moments and memories live and quietly bloom.",
      presence: "Synced in real-time",
      btn: "Continue",
      leftCx: 95.0,
      rightCx: 145.0,
      mandorlaColor: AppColors.softGold,
      mandorlaOpacity: 0.75,
      dotRadius: 5.0,
    ),
    (
      title: "Closer, every day.",
      desc: "Tactile daily questions, gentle pulses, and micro-journals created to keep the flame warm.",
      presence: "Paired intimacy check-in",
      btn: "Next Journey",
      leftCx: 105.0,
      rightCx: 135.0,
      mandorlaColor: AppColors.secondaryContainer,
      mandorlaOpacity: 0.9,
      dotRadius: 6.0,
    ),
    (
      title: "Just the two of you.",
      desc: "Zero followers, zero algorithms. An encrypted sanctuary crafted exclusively for your bond.",
      presence: "Encrypted dual space",
      btn: "Begin Sanctuary",
      leftCx: 112.0,
      rightCx: 128.0,
      mandorlaColor: AppColors.primary,
      mandorlaOpacity: 0.85,
      dotRadius: 7.0,
    ),
  ];

  void _next() {
    if (_currentStep < _slides.length - 1) {
      setState(() => _currentStep++);
    } else {
      widget.onFinish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_currentStep];
    final markSpec = RingMarkSpec.onboarding.copyWith(
      leftCx: slide.leftCx,
      rightCx: slide.rightCx,
      mandorlaColor: slide.mandorlaColor,
      mandorlaOpacity: slide.mandorlaOpacity,
      dotRadius: slide.dotRadius,
    );

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.margin,
            vertical: AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Navigation Row: Step pills + Skip button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: List.generate(3, (index) {
                      final isActive = index == _currentStep;
                      return AnimatedContainer(
                        duration: AppDurations.medium,
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.only(right: 6),
                        height: 6,
                        width: isActive ? 28 : 6,
                        decoration: BoxDecoration(
                          color: isActive ? AppColors.primary : AppColors.outlineVariant,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                      );
                    }),
                  ),
                  TextButton(
                    onPressed: widget.onSkip,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    ),
                    child: Text(
                      'Skip',
                      style: AppText.labelLg.c(AppColors.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // Hero Visual Stage with Interlocking Rings and Glowing Backdrop
              Container(
                constraints: const BoxConstraints(minHeight: 290),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  border: Border.all(color: AppColors.ghostBorder),
                  boxShadow: AppShadows.level1,
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Radiant atmospheric ambient glows
                    const Positioned(
                      top: -40,
                      left: -40,
                      child: AmbientGlow(
                        size: 200,
                        color: AppColors.primaryFixed,
                        opacity: 0.35,
                      ),
                    ),
                    const Positioned(
                      bottom: -30,
                      right: -30,
                      child: AmbientGlow(
                        size: 190,
                        color: AppColors.secondaryFixed,
                        opacity: 0.45,
                      ),
                    ),

                    // Central Art Canvas
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedCouplionMark(
                            spec: markSpec,
                            width: 220,
                            duration: AppDurations.slow,
                          ),
                          const SizedBox(height: AppSpacing.sm),

                          // Presence Status Badge
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceBright,
                              borderRadius: BorderRadius.circular(AppRadius.full),
                              boxShadow: AppShadows.level1,
                              border: Border.all(color: AppColors.ghostBorder),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const PingDot(
                                  size: 8,
                                  color: AppColors.primary,
                                  haloColor: AppColors.secondary,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Text(
                                  slide.presence,
                                  style: AppText.labelSm
                                      .c(AppColors.onSurfaceVariant)
                                      .w(FontWeight.w500),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Editorial Typography
              AnimatedSwitcher(
                duration: AppDurations.fast,
                child: Column(
                  key: ValueKey(_currentStep),
                  children: [
                    Text(
                      slide.title,
                      textAlign: TextAlign.center,
                      style: AppText.headlineLg.c(AppColors.onSurface).semi,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                      child: Text(
                        slide.desc,
                        textAlign: TextAlign.center,
                        style: AppText.bodyLg.c(AppColors.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Secondary Previews / Journey Map
              Row(
                children: [
                  Expanded(
                    child: CouplionCard(
                      onTap: () => setState(() => _currentStep = 1),
                      backgroundColor: AppColors.surfaceContainer,
                      padding: const EdgeInsets.all(12),
                      borderRadius: AppRadius.lg,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.favorite_rounded,
                                size: 16,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'STEP 02',
                                style: AppText.labelSm
                                    .c(AppColors.secondary)
                                    .w(FontWeight.w600)
                                    .tracking(0.5),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Closer, everyday',
                            style: AppText.headlineSm.c(AppColors.onSurface).copyWith(fontSize: 15),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Shared check-ins & quiet notes',
                            style: AppText.bodySm.c(AppColors.onSurfaceVariant),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: CouplionCard(
                      onTap: () => setState(() => _currentStep = 2),
                      backgroundColor: AppColors.surfaceContainer,
                      padding: const EdgeInsets.all(12),
                      borderRadius: AppRadius.lg,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.lock_rounded,
                                size: 16,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'STEP 03',
                                style: AppText.labelSm
                                    .c(AppColors.secondary)
                                    .w(FontWeight.w600)
                                    .tracking(0.5),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Just two of you',
                            style: AppText.headlineSm.c(AppColors.onSurface).copyWith(fontSize: 15),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Encrypted, ad-free intimacy',
                            style: AppText.bodySm.c(AppColors.onSurfaceVariant),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // Intimate Mini Photo Strip
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: AppColors.ghostBorder),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.input),
                      child: Image.asset(
                        'assets/images/onboarding_hands.jpg',
                        width: 44,
                        height: 44,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Archive of Shared Moments',
                            style: AppText.labelLg.c(AppColors.onSurface),
                          ),
                          Text(
                            'Photos and capsules built for pairs',
                            style: AppText.bodySm.c(AppColors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.auto_stories_rounded,
                      color: AppColors.secondary,
                      size: 20,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Primary Continue Button
              CouplionButton(
                label: slide.btn,
                onPressed: _next,
                trailingIcon: Icons.arrow_forward_rounded,
                height: 56,
                radius: AppRadius.lg,
              ),
              const SizedBox(height: AppSpacing.sm),

              // Privacy reassurance
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.shield_outlined,
                    size: 15,
                    color: AppColors.secondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'No social feeds. Just intimacy.',
                    style: AppText.labelSm.c(AppColors.onSurfaceVariant),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
