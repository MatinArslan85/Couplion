import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../widgets/couplion_button.dart';
import '../widgets/couplion_card.dart';
import '../widgets/couplion_mark.dart';
import '../widgets/presence_indicators.dart';

class HomeDashboardScreen extends StatefulWidget {
  const HomeDashboardScreen({
    super.key,
    this.onNavigateToChat,
    this.onNavigateToMemories,
  });

  final VoidCallback? onNavigateToChat;
  final VoidCallback? onNavigateToMemories;

  @override
  State<HomeDashboardScreen> createState() => _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends State<HomeDashboardScreen> {
  bool _pokeSent = false;
  bool _questionAnswered = false;

  void _sendPoke() {
    HapticFeedback.mediumImpact();
    setState(() => _pokeSent = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Poke sent! Heartbeat felt on Liam’s phone ❤️'),
        duration: Duration(seconds: 2),
      ),
    );
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _pokeSent = false);
    });
  }

  void _showAnswerDialog() {
    final controller = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: EdgeInsets.only(
            left: AppSpacing.margin,
            right: AppSpacing.margin,
            top: AppSpacing.md,
            bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.xl,
          ),
          decoration: const BoxDecoration(
            color: AppColors.surfaceBright,
            borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
            boxShadow: AppShadows.level3,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Today’s Question',
                style: AppText.labelSm.c(AppColors.secondary).semi.tracking(1.0),
              ),
              const SizedBox(height: 4),
              Text(
                '“What is one little thing I do that makes you smile?”',
                style: AppText.headlineSm.c(AppColors.onSurface).semi,
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: controller,
                maxLines: 3,
                autofocus: true,
                style: AppText.bodyMd.c(AppColors.onSurface),
                decoration: InputDecoration(
                  hintText: 'Share your warm thought with Liam...',
                  hintStyle: AppText.bodyMd.c(AppColors.outline),
                  filled: true,
                  fillColor: AppColors.surfaceContainerLowest,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    borderSide: const BorderSide(color: AppColors.ghostBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.input),
                    borderSide: const BorderSide(color: AppColors.primaryContainer, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              CouplionButton(
                label: 'Reveal Answers Together',
                trailingIcon: Icons.lock_open_rounded,
                onPressed: () {
                  Navigator.pop(context);
                  setState(() => _questionAnswered = true);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Answer shared! Liam’s response is now unlocked ✨'),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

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
          // Sub-Header Status & Greeting
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Good morning, Elena',
                    style: AppText.headlineMd.c(AppColors.onSurface).semi,
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.secondary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Elena & Liam',
                        style: AppText.bodySm.c(AppColors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                children: [
                  // Presence Pill
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      boxShadow: AppShadows.level1,
                    ),
                    child: Row(
                      children: [
                        const PingDot(
                          size: 7,
                          color: AppColors.tertiaryContainer,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Liam is active',
                          style: AppText.labelSm.c(AppColors.onSurface).semi,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  // Notification button
                  Stack(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: const BoxDecoration(
                          color: AppColors.surfaceContainer,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.notifications_none_rounded,
                          size: 20,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                      Positioned(
                        top: 6,
                        right: 6,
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
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // 1. Hero Relationship Counter
          CouplionCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Stack(
              children: [
                // Watermark Interlocking Rings
                const Positioned(
                  top: -24,
                  right: -24,
                  child: Opacity(
                    opacity: 0.05,
                    child: CustomPaint(
                      size: Size(140, 90),
                      painter: RingMarkPainter(RingMarkSpec.brand),
                    ),
                  ),
                ),
                Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryFixed.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.favorite_rounded,
                            size: 14,
                            color: AppColors.onSecondaryFixedVariant,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'TOGETHER FOR',
                            style: AppText.labelSm
                                .c(AppColors.onSecondaryFixedVariant)
                                .semi
                                .tracking(1.0),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '742 days',
                      style: AppText.displayLgMobile.c(AppColors.primary).bold,
                    ),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'Since October 14, 2022 • ',
                            style: AppText.bodySm.c(AppColors.onSurfaceVariant),
                          ),
                          TextSpan(
                            text: '2 years, 11 days',
                            style: AppText.bodySm.c(AppColors.onSurface).semi,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    // Progress Bar
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      child: Container(
                        height: 6,
                        color: AppColors.surfaceContainer,
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: 0.74,
                          child: Container(color: AppColors.primaryContainer),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '700 days celebrated',
                          style: AppText.labelSm.c(AppColors.outline),
                        ),
                        Text(
                          '800 days in 58d',
                          style: AppText.labelSm.c(AppColors.primary).semi,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // 2. Daily Intimate Question Card
          CouplionCard(
            backgroundColor: AppColors.surfaceContainerLow,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryFixed.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.schedule_rounded, size: 14, color: AppColors.onSecondaryFixed),
                          const SizedBox(width: 4),
                          Text(
                            'Today’s Question • 18 hrs left',
                            style: AppText.labelSm.c(AppColors.onSecondaryFixed).semi,
                          ),
                        ],
                      ),
                    ),
                    Text('#328', style: AppText.labelSm.c(AppColors.onSurfaceVariant)),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  '“What is one little thing I do that makes you smile?”',
                  style: AppText.headlineSm.c(AppColors.onSurface).semi,
                ),
                const SizedBox(height: AppSpacing.md),

                // Partner status
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(AppRadius.base),
                    boxShadow: AppShadows.level1,
                  ),
                  child: Row(
                    children: [
                      Stack(
                        children: [
                          ClipOval(
                            child: Image.asset(
                              'assets/images/liam_question.jpg',
                              width: 36,
                              height: 36,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            bottom: -1,
                            right: -1,
                            child: Container(
                              width: 14,
                              height: 14,
                              decoration: const BoxDecoration(
                                color: AppColors.primaryContainer,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.check, size: 10, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Liam has answered',
                              style: AppText.labelMd.c(AppColors.onSurface).semi,
                            ),
                            Text(
                              _questionAnswered
                                  ? '“When you reach for my hand while reading”'
                                  : 'Reveal your heart to unlock his response',
                              style: AppText.bodySm.c(
                                _questionAnswered ? AppColors.primary : AppColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                CouplionButton(
                  label: _questionAnswered ? 'Answer Revealed ✨' : 'Answer Together',
                  leadingIcon: _questionAnswered ? Icons.check_rounded : Icons.lock_rounded,
                  onPressed: _showAnswerDialog,
                  height: 48,
                  radius: AppRadius.input,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // 3. Quick Actions Grid (4 Tiles)
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: AppSpacing.sm,
            mainAxisSpacing: AppSpacing.sm,
            childAspectRatio: 1.35,
            children: [
              // Poke Button
              CouplionCard(
                onTap: _sendPoke,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: AppColors.secondaryFixed,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(Icons.touch_app_rounded, color: AppColors.onSecondaryFixed, size: 20),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      _pokeSent ? 'Poke Sent! ❤️' : 'Send a Poke',
                      style: AppText.labelLg.c(AppColors.onSurface).semi,
                    ),
                    Text('Gentle heartbeat ping', style: AppText.bodySm.c(AppColors.onSurfaceVariant)),
                  ],
                ),
              ),

              // Play Together
              CouplionCard(
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Couple quiz & mini-games coming right up!')),
                  );
                },
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: AppColors.tertiaryFixed,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(Icons.casino_rounded, color: AppColors.onTertiaryFixed, size: 20),
                      ),
                    ),
                    const Spacer(),
                    Text('Play Together', style: AppText.labelLg.c(AppColors.onSurface).semi),
                    Text('Quiz & mini-games', style: AppText.bodySm.c(AppColors.onSurfaceVariant)),
                  ],
                ),
              ),

              // Add Memory
              CouplionCard(
                onTap: widget.onNavigateToMemories,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: AppColors.surfaceContainerHigh,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(Icons.auto_stories_rounded, color: AppColors.primaryContainer, size: 20),
                      ),
                    ),
                    const Spacer(),
                    Text('Add Memory', style: AppText.labelLg.c(AppColors.onSurface).semi),
                    Text('Photos & notes', style: AppText.bodySm.c(AppColors.onSurfaceVariant)),
                  ],
                ),
              ),

              // Anniversaries
              CouplionCard(
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Opening shared milestone timeline...')),
                  );
                },
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.secondaryFixed.withValues(alpha: 0.5),
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(Icons.event_repeat_rounded, color: AppColors.secondary, size: 20),
                      ),
                    ),
                    const Spacer(),
                    Text('Anniversaries', style: AppText.labelLg.c(AppColors.onSurface).semi),
                    Text('Shared timeline', style: AppText.bodySm.c(AppColors.onSurfaceVariant)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // 4. Upcoming Special Day Card
          CouplionCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppRadius.input),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('NOV', style: AppText.labelSm.c(AppColors.primaryContainer).bold),
                      Text('2', style: AppText.headlineSm.c(AppColors.primaryContainer).bold),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.secondaryFixed,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                        child: Text(
                          '12 days left',
                          style: AppText.labelSm.c(AppColors.onSecondaryFixed).semi,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Liam’s 27th Birthday',
                        style: AppText.labelLg.c(AppColors.onSurface).semi,
                      ),
                      Text(
                        'Gift secretly hidden in draft box',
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

          // 5. Recent Moments Activity Feed
          CouplionCard(
            backgroundColor: AppColors.surfaceContainerLow,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'RECENT MOMENTS',
                      style: AppText.labelSm.c(AppColors.outline).semi.tracking(1.0),
                    ),
                    GestureDetector(
                      onTap: widget.onNavigateToMemories,
                      child: Text(
                        'View all',
                        style: AppText.labelSm.c(AppColors.primary).semi,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.base),
                      child: Image.asset(
                        'assets/images/paris_cafe.jpg',
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: 'Liam added a photo to ',
                                  style: AppText.labelLg.c(AppColors.onSurface),
                                ),
                                TextSpan(
                                  text: 'Paris Trip 2023',
                                  style: AppText.labelLg.c(AppColors.primary).semi,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '2 hours ago • “Found this disposable camera shot!”',
                            style: AppText.bodySm.c(AppColors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.photo_camera_rounded, size: 18, color: AppColors.outline),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ),
    );
  }
}
