import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../widgets/ambient_glow.dart';
import '../widgets/couplion_button.dart';
import '../widgets/couplion_mark.dart';
import '../widgets/presence_indicators.dart';

class PartnerInvitationScreen extends StatefulWidget {
  const PartnerInvitationScreen({
    super.key,
    required this.onPaired,
  });

  final VoidCallback onPaired;

  @override
  State<PartnerInvitationScreen> createState() => _PartnerInvitationScreenState();
}

class _PartnerInvitationScreenState extends State<PartnerInvitationScreen> {
  final String _code = 'CPL-892';
  bool _codeCopied = false;
  bool _linkCopied = false;

  void _copyCode() {
    Clipboard.setData(ClipboardData(text: _code));
    setState(() => _codeCopied = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Pairing code copied: $_code'),
        duration: const Duration(seconds: 2),
      ),
    );
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _codeCopied = false);
    });
  }

  void _copyLink() {
    Clipboard.setData(ClipboardData(text: 'https://couplion.app/pair/$_code'));
    setState(() => _linkCopied = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Invitation link copied to clipboard'),
        duration: Duration(seconds: 2),
      ),
    );
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _linkCopied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Custom spec for awaiting partner resonance: right ring is dashed!
    const markSpec = RingMarkSpec(
      viewBox: Size(280, 176),
      cy: 88,
      radius: 54,
      stroke: 5,
      leftCx: 112,
      rightCx: 168,
      mandorlaTop: 46,
      mandorlaBottom: 130,
      mandorlaHalfWidth: 12,
      dotTopY: 46,
      dotBottomY: 130,
      dotRadius: 3.5,
      leftColor: AppColors.secondary,
      rightColor: AppColors.secondary,
      leftOpacity: 0.35,
      rightOpacity: 0.25,
      rightDashed: true,
      mandorlaColor: AppColors.tertiaryFixed,
      mandorlaOpacity: 0.45,
      dotColor: AppColors.primary,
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
              // Top emotional status badge
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryContainer,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    boxShadow: AppShadows.level1,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const PulseDot(
                        size: 8,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        'PRIVATE SPACE CREATED',
                        style: AppText.labelSm
                            .c(AppColors.onSecondaryContainer)
                            .semi
                            .tracking(1.0),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              Text(
                'Every world is better together.',
                textAlign: TextAlign.center,
                style: AppText.headlineLg.c(AppColors.onSurface).semi,
              ),
              const SizedBox(height: 4),
              Text(
                'Invite your special person to create your private space together.',
                textAlign: TextAlign.center,
                style: AppText.bodyMd.c(AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Interactive Dual-Ring & Resonance Card
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.lg,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(color: AppColors.ghostBorder),
                  boxShadow: AppShadows.level1,
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Background ambient glow
                    const AmbientGlow(
                      size: 200,
                      color: AppColors.secondaryFixed,
                      opacity: 0.35,
                    ),

                    // Resonating SVG rings
                    const CustomPaint(
                      size: Size(260, 160),
                      painter: RingMarkPainter(markSpec),
                    ),

                    // Partner Nodes
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              // Left: You
                              Column(
                                children: [
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Container(
                                        width: 64,
                                        height: 64,
                                        padding: const EdgeInsets.all(3),
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: AppColors.surfaceContainer,
                                          boxShadow: AppShadows.level2,
                                        ),
                                        child: ClipOval(
                                          child: Image.asset(
                                            'assets/images/invite_you.jpg',
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        bottom: 0,
                                        right: 0,
                                        child: Container(
                                          width: 20,
                                          height: 20,
                                          decoration: const BoxDecoration(
                                            color: AppColors.primary,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.favorite_rounded,
                                            size: 12,
                                            color: AppColors.onPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'You',
                                    style: AppText.labelSm.c(AppColors.onSurface).semi,
                                  ),
                                ],
                              ),

                              // Right: Partner (Interactive preview to test pairing)
                              GestureDetector(
                                onTap: widget.onPaired,
                                child: Column(
                                  children: [
                                    Stack(
                                      alignment: Alignment.center,
                                      children: [
                                        const PingDot(
                                          size: 64,
                                          color: AppColors.secondaryFixed,
                                          haloColor: AppColors.secondaryFixedDim,
                                        ),
                                        Container(
                                          width: 48,
                                          height: 48,
                                          decoration: const BoxDecoration(
                                            color: AppColors.surfaceContainerLowest,
                                            shape: BoxShape.circle,
                                            boxShadow: AppShadows.level1,
                                          ),
                                          child: const Icon(
                                            Icons.person_add_rounded,
                                            color: AppColors.secondary,
                                            size: 24,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Partner (Tap to simulate)',
                                      style: AppText.labelSm.c(AppColors.secondary).w(FontWeight.w500),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),

                          // Heartbeat status pill
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(AppRadius.full),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const PulseDot(
                                  size: 6,
                                  color: AppColors.secondary,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Text(
                                  'Waiting for your partner to join...',
                                  style: AppText.bodySm.c(AppColors.onSurfaceVariant).italic,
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

              // Pairing Code Box
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(color: AppColors.ghostBorder),
                  boxShadow: AppShadows.level1,
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.key_rounded,
                          size: 16,
                          color: AppColors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'YOUR PRIVATE PAIRING CODE',
                          style: AppText.labelSm
                              .c(AppColors.onSurfaceVariant)
                              .semi
                              .tracking(1.0),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Code Presentation Pill
                    GestureDetector(
                      onTap: _copyCode,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(AppRadius.input),
                          border: Border.all(color: AppColors.ghostBorder),
                          boxShadow: AppShadows.level1,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const SizedBox(width: 32),
                            Text(
                              'CPL - 892',
                              style: AppText.headlineMd
                                  .c(AppColors.primary)
                                  .bold
                                  .tracking(4.0),
                            ),
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(AppRadius.base),
                              ),
                              child: Icon(
                                _codeCopied ? Icons.check_rounded : Icons.content_copy_rounded,
                                size: 18,
                                color: _codeCopied ? AppColors.primary : AppColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          size: 14,
                          color: AppColors.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Code expires in 48 hours for your privacy.',
                          style: AppText.labelSm.c(AppColors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Action buttons
              CouplionButton(
                label: 'Send Invitation Link',
                trailingIcon: Icons.ios_share_rounded,
                onPressed: _copyLink,
                height: 50,
                radius: AppRadius.input,
              ),
              const SizedBox(height: AppSpacing.sm),

              CouplionButton(
                label: _linkCopied ? 'Link Copied!' : 'Copy Link',
                leadingIcon: _linkCopied ? Icons.check_rounded : Icons.link_rounded,
                variant: CouplionButtonVariant.soft,
                onPressed: _copyLink,
                height: 50,
                radius: AppRadius.input,
              ),
              const SizedBox(height: AppSpacing.md),

              // Privacy reassurance
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.tertiaryFixed.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(AppRadius.input),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.lock_rounded,
                      size: 18,
                      color: AppColors.tertiary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '100% Private & Direct. ',
                              style: AppText.bodySm.c(AppColors.tertiary).semi,
                            ),
                            TextSpan(
                              text: 'Only one partner can join this space. No algorithms, no outside viewers.',
                              style: AppText.bodySm.c(AppColors.onTertiaryFixedVariant),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      ),
    );
  }
}
