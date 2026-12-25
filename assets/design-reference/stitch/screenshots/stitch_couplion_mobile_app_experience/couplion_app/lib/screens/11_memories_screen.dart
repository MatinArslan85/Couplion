import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/couplion_card.dart';

class MemoriesScreen extends StatefulWidget {
  const MemoriesScreen({super.key});

  @override
  State<MemoriesScreen> createState() => _MemoriesScreenState();
}

class _MemoriesScreenState extends State<MemoriesScreen> {
  int _selectedView = 0; // 0: Timeline, 1: Albums, 2: Map
  bool _isPlayingVoiceNote = false;

  void _showAddMemorySheet() {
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
                'Preserve a Shared Moment',
                style: AppText.headlineSm.c(AppColors.onSurface).semi,
              ),
              const SizedBox(height: 4),
              Text(
                'Add photos, notes, or audio to your archival timeline.',
                style: AppText.bodySm.c(AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: _buildAddOption(
                      icon: Icons.photo_library_rounded,
                      label: 'Photos',
                      onTap: () {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Photo added to October 2024!')),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _buildAddOption(
                      icon: Icons.mic_rounded,
                      label: 'Voice Note',
                      onTap: () {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Voice note recorded and saved.')),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _buildAddOption(
                      icon: Icons.lock_clock_rounded,
                      label: 'Time Capsule',
                      onTap: () {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Time Capsule created.')),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAddOption({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.ghostBorder),
        ),
        child: Column(
          children: [
            Icon(icon, color: AppColors.primaryContainer, size: 28),
            const SizedBox(height: 6),
            Text(label, style: AppText.labelSm.c(AppColors.onSurface).semi),
          ],
        ),
      ),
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
          // Top Editorial Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Our Memories',
                    style: AppText.headlineLg.c(AppColors.primary).semi,
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text('128 Photos', style: AppText.labelMd.c(AppColors.onSurfaceVariant)),
                      const SizedBox(width: 6),
                      Container(
                        width: 4,
                        height: 4,
                        decoration: const BoxDecoration(
                          color: AppColors.outlineVariant,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text('14 Milestones', style: AppText.labelMd.c(AppColors.onSurfaceVariant)),
                      const SizedBox(width: 6),
                      Container(
                        width: 4,
                        height: 4,
                        decoration: const BoxDecoration(
                          color: AppColors.outlineVariant,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text('2 Years', style: AppText.labelMd.c(AppColors.onSurfaceVariant)),
                    ],
                  ),
                ],
              ),
              // Action Pill Button
              InkWell(
                onTap: _showAddMemorySheet,
                borderRadius: BorderRadius.circular(AppRadius.full),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    boxShadow: AppShadows.primaryGlow,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.add_rounded, size: 18, color: AppColors.onPrimary),
                      const SizedBox(width: 4),
                      Text(
                        'Add Memory',
                        style: AppText.labelLg.c(AppColors.onPrimary).semi,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // View Switcher (Timeline, Albums, Map)
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
            child: Row(
              children: [
                _buildSegmentButton(0, 'Timeline'),
                _buildSegmentButton(1, 'Albums'),
                _buildSegmentButton(2, 'Map'),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Milestone 1: October 2024
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Date Marker Pin
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.secondaryFixed.withValues(alpha: 0.6),
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'October 2024',
                    style: AppText.headlineSm.c(AppColors.primary).semi,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '— Autumn Getaway',
                    style: AppText.bodySm.c(AppColors.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // Editorial Collage Card
              CouplionCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Main Hero Photo
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.input),
                          child: Image.asset(
                            'assets/images/vermont_cabin.jpg',
                            height: 200,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Colors.black54, Colors.transparent],
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'First weekend cabin in Vermont',
                                  style: AppText.bodyMd.c(Colors.white).semi,
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.25),
                                    borderRadius: BorderRadius.circular(AppRadius.full),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.pin_drop_rounded, size: 12, color: Colors.white),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Stowe, VT',
                                        style: AppText.labelSm.c(Colors.white),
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
                    const SizedBox(height: AppSpacing.sm),

                    // Sub-Collage: Mini image & Note Card
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.input),
                            child: Image.asset(
                              'assets/images/hearth_hands.jpg',
                              height: 110,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Container(
                            height: 110,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(AppRadius.input),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.secondaryFixed.withValues(alpha: 0.6),
                                    borderRadius: BorderRadius.circular(AppRadius.full),
                                  ),
                                  child: Text(
                                    'Liam & Elena',
                                    style: AppText.labelSm.c(AppColors.onSecondaryContainer),
                                  ),
                                ),
                                Text(
                                  '“We took the backroads and lost all signal for three whole days...”',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.bodySm.c(AppColors.onSurfaceVariant).italic,
                                ),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.favorite_rounded,
                                      size: 14,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Saved by both',
                                      style: AppText.labelSm.c(AppColors.primary),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Audio Voice Note Component
                    InkWell(
                      onTap: () {
                        setState(() => _isPlayingVoiceNote = !_isPlayingVoiceNote);
                      },
                      borderRadius: BorderRadius.circular(AppRadius.input),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: _isPlayingVoiceNote
                              ? AppColors.primaryContainer
                              : AppColors.surfaceContainer,
                          borderRadius: BorderRadius.circular(AppRadius.input),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: _isPlayingVoiceNote
                                        ? AppColors.surfaceContainerLowest
                                        : AppColors.secondaryFixed,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    _isPlayingVoiceNote
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 18,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _isPlayingVoiceNote
                                          ? 'Playing... 0:18s'
                                          : 'Voice note from Liam • 0:42s',
                                      style: AppText.labelMd.c(
                                        _isPlayingVoiceNote
                                            ? AppColors.onPrimary
                                            : AppColors.onSurface,
                                      ).semi,
                                    ),
                                    Text(
                                      'Whispered by the woodstove',
                                      style: AppText.labelSm.c(
                                        _isPlayingVoiceNote
                                            ? AppColors.onPrimaryContainer
                                            : AppColors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            // Mini Waveform
                            Row(
                              children: List.generate(8, (i) {
                                final h = [6.0, 12.0, 8.0, 14.0, 10.0, 16.0, 8.0, 12.0][i];
                                return Container(
                                  width: 2.5,
                                  height: h,
                                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                                  decoration: BoxDecoration(
                                    color: _isPlayingVoiceNote
                                        ? AppColors.secondaryContainer
                                        : AppColors.secondary,
                                    borderRadius: BorderRadius.circular(AppRadius.full),
                                  ),
                                );
                              }),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Milestone 2: July 2024 (Polaroid Clean Card)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: AppColors.secondary,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.secondaryFixedDim.withValues(alpha: 0.5),
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'July 2024',
                    style: AppText.headlineSm.c(AppColors.primary).semi,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '— Two Year Anniversary',
                    style: AppText.bodySm.c(AppColors.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // Polaroid-style Card
              CouplionCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  children: [
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.base),
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: Image.asset(
                              'assets/images/rooftop_dinner.jpg',
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceContainerLowest.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(AppRadius.full),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.auto_awesome_rounded,
                                  size: 14,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '730 Days',
                                  style: AppText.labelSm.c(AppColors.primary).semi,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      '“Still looking at you the exact same way.”',
                      textAlign: TextAlign.center,
                      style: AppText.headlineSm.c(AppColors.primary).semi,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'July 22, 2024 • Sunset in Brooklyn',
                      style: AppText.labelMd.c(AppColors.outline),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Locked Time Capsule Card
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  AppColors.tertiaryContainer,
                  Color(0xFF384336),
                  Color(0xFF283226),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(AppRadius.card),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x28293328),
                  offset: Offset(0, 8),
                  blurRadius: 24,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.lock_clock_rounded,
                            color: AppColors.secondaryFixed,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'TIME CAPSULE',
                              style: AppText.labelSm
                                  .c(AppColors.secondaryFixed)
                                  .semi
                                  .tracking(1.0),
                            ),
                            Text(
                              'Opens Oct 14, 2025',
                              style: AppText.headlineSm.c(AppColors.surfaceBright).semi,
                            ),
                          ],
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                      child: Text(
                        '228d : 14h',
                        style: AppText.labelSm.c(AppColors.surfaceBright).semi,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Secret letters Liam and Elena wrote to each other on their road trip.',
                        style: AppText.bodySm.c(AppColors.surfaceContainerHigh),
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          decoration: const BoxDecoration(
                            color: AppColors.secondaryFixed,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Text(
                              'L',
                              style: AppText.labelSm.c(AppColors.primary).bold,
                            ),
                          ),
                        ),
                        Transform.translate(
                          offset: const Offset(-6, 0),
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: const BoxDecoration(
                              color: AppColors.primaryFixed,
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                'E',
                                style: AppText.labelSm.c(AppColors.primary).bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Suggestion Pill
          Center(
            child: InkWell(
              onTap: _showAddMemorySheet,
              borderRadius: BorderRadius.circular(AppRadius.full),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.add_circle_outline_rounded, size: 16, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Text(
                      'Tap + to capture your next memory together.',
                      style: AppText.labelMd.c(AppColors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ),
    );
  }

  Widget _buildSegmentButton(int index, String label) {
    final isSelected = _selectedView == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedView = index),
        child: AnimatedContainer(
          duration: AppDurations.fast,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.surfaceContainerLowest : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.full),
            boxShadow: isSelected ? AppShadows.level1 : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppText.labelMd.c(isSelected ? AppColors.primary : AppColors.onSurfaceVariant).copyWith(
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
