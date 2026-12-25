import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/ambient_glow.dart';
import '../widgets/couplion_card.dart';
import '../widgets/couplion_mark.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.onSignOut,
  });

  final VoidCallback onSignOut;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _biometricEnabled = true;
  bool _widgetPrivacyEnabled = true;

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
          // Header Profile Sanctuary Card
          CouplionCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Positioned(
                  top: -20,
                  child: AmbientGlow(
                    size: 160,
                    color: AppColors.primaryFixed,
                    opacity: 0.35,
                  ),
                ),
                Column(
                  children: [
                    // Interlinked Avatars with Rings
                    SizedBox(
                      height: 80,
                      width: 150,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          const Opacity(
                            opacity: 0.4,
                            child: CustomPaint(
                              size: Size(130, 70),
                              painter: RingMarkPainter(RingMarkSpec.brand),
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _buildAvatar('assets/images/elena_profile.jpg'),
                              Transform.translate(
                                offset: const Offset(-12, 0),
                                child: _buildAvatar('assets/images/liam_profile.jpg'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    Text(
                      'Elena & Liam’s Sanctuary',
                      textAlign: TextAlign.center,
                      style: AppText.headlineMd.c(AppColors.onSurface).semi,
                    ),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: 'Connected since October 14, 2022 ',
                            style: AppText.bodySm.c(AppColors.outline),
                          ),
                          TextSpan(
                            text: '(742 days)',
                            style: AppText.bodySm.c(AppColors.primaryContainer).semi,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Membership Badge
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryFixed.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.stars_rounded, size: 15, color: AppColors.primary),
                          const SizedBox(width: 6),
                          Text(
                            'Couplion Plus Member',
                            style: AppText.labelSm.c(AppColors.primary).semi,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Dual Activity Summary Strip
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(AppRadius.base),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildStatItem('1,248', 'Memories Shared'),
                          Container(width: 1, height: 24, color: AppColors.surfaceVariant),
                          _buildStatItem('419', 'Daily Prompts'),
                          Container(width: 1, height: 24, color: AppColors.surfaceVariant),
                          _buildStatItem('98.4%', 'Synchrony'),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Section 1: Couple Space
          _buildSectionHeader(Icons.favorite_rounded, 'COUPLE SPACE'),
          CouplionCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _buildActionRow(
                  icon: Icons.event_note_rounded,
                  title: 'Relationship Start Date & Milestones',
                  subtitle: 'Oct 14, 2022 • 12 active milestones',
                  onTap: () {},
                ),
                const Divider(height: 1, color: AppColors.surfaceContainer),
                _buildActionRow(
                  icon: Icons.notifications_active_rounded,
                  title: 'Anniversaries & Reminders',
                  subtitle: 'Next: First Road Trip (18 days)',
                  onTap: () {},
                ),
                const Divider(height: 1, color: AppColors.surfaceContainer),
                _buildActionRow(
                  icon: Icons.badge_rounded,
                  title: 'Custom Nicknames',
                  subtitle: '“Lulu” & “Bear”',
                  onTap: () {},
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Section 2: Privacy & Security
          _buildSectionHeader(Icons.lock_rounded, 'PRIVACY & SECURITY'),
          CouplionCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _buildActionRow(
                  icon: Icons.key_rounded,
                  iconColor: AppColors.tertiary,
                  title: 'End-to-End Encryption Keys',
                  subtitle: 'Verified on this and Liam\'s device',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.tertiaryContainer,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.chevron_right_rounded, color: AppColors.outline),
                    ],
                  ),
                  onTap: () {},
                ),
                const Divider(height: 1, color: AppColors.surfaceContainer),
                _buildToggleRow(
                  icon: Icons.fingerprint_rounded,
                  iconColor: AppColors.tertiary,
                  title: 'App Lock (FaceID / Biometric)',
                  subtitle: 'Require biometrics on launch',
                  value: _biometricEnabled,
                  onChanged: (v) => setState(() => _biometricEnabled = v),
                ),
                const Divider(height: 1, color: AppColors.surfaceContainer),
                _buildToggleRow(
                  icon: Icons.widgets_rounded,
                  iconColor: AppColors.tertiary,
                  title: 'Lock Screen Widget Privacy',
                  subtitle: 'Blur couple photos when locked',
                  value: _widgetPrivacyEnabled,
                  onChanged: (v) => setState(() => _widgetPrivacyEnabled = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Section 3: Preferences
          _buildSectionHeader(Icons.tune_rounded, 'PREFERENCES'),
          CouplionCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _buildActionRow(
                  icon: Icons.schedule_rounded,
                  iconColor: AppColors.secondary,
                  title: 'Daily Question Notification Time',
                  subtitle: 'Both notified at the same moment',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.secondaryFixed.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(AppRadius.base),
                        ),
                        child: Text(
                          '9:00 PM',
                          style: AppText.labelSm.c(AppColors.primaryContainer).semi,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right_rounded, color: AppColors.outline),
                    ],
                  ),
                  onTap: () {},
                ),
                const Divider(height: 1, color: AppColors.surfaceContainer),
                _buildActionRow(
                  icon: Icons.vibration_rounded,
                  iconColor: AppColors.secondary,
                  title: 'Love Poke Vibration Intensity',
                  subtitle: 'Tactile heartbeat tap sync',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Heartbeat Gentle', style: AppText.labelMd.c(AppColors.outline)),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right_rounded, color: AppColors.outline),
                    ],
                  ),
                  onTap: () {},
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),

          // Section 4: Membership & Account
          _buildSectionHeader(Icons.loyalty_rounded, 'MEMBERSHIP & ACCOUNT'),
          CouplionCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _buildActionRow(
                  icon: Icons.verified_rounded,
                  iconColor: AppColors.primary,
                  title: 'Couplion Premium',
                  subtitle: 'Active • Renews Oct 2025',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Manage', style: AppText.labelSm.c(AppColors.primary).semi),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right_rounded, color: AppColors.outline),
                    ],
                  ),
                  onTap: () {},
                ),
                const Divider(height: 1, color: AppColors.surfaceContainer),
                _buildActionRow(
                  icon: Icons.download_for_offline_rounded,
                  title: 'Export Our Data & Memories',
                  subtitle: 'Archive offline album, notes & voice memos',
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Preparing secure archival export...')),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Sign Out & Version Info
          Center(
            child: Column(
              children: [
                TextButton(
                  onPressed: widget.onSignOut,
                  child: Text(
                    'Sign Out',
                    style: AppText.labelLg.c(AppColors.secondary).semi,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Couplion v2.4.1 (Build 182) • Sanctuary Manifesto',
                  style: AppText.labelSm.c(AppColors.outline),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ),
    );
  }

  Widget _buildAvatar(String asset) {
    return Stack(
      children: [
        Container(
          width: 58,
          height: 58,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.surfaceContainerLowest,
            boxShadow: AppShadows.level1,
            border: Border.all(color: AppColors.ghostBorder),
          ),
          child: ClipOval(
            child: Image.asset(asset, fit: BoxFit.cover),
          ),
        ),
        Positioned(
          bottom: 0,
          right: 0,
          child: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: AppColors.tertiaryContainer,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatItem(String val, String label) {
    return Column(
      children: [
        Text(val, style: AppText.labelLg.c(AppColors.primary).semi),
        Text(label, style: AppText.labelSm.c(AppColors.outline)),
      ],
    );
  }

  Widget _buildSectionHeader(IconData icon, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.outline),
          const SizedBox(width: 6),
          Text(
            title,
            style: AppText.labelSm.c(AppColors.outline).semi.tracking(1.0),
          ),
        ],
      ),
    );
  }

  Widget _buildActionRow({
    required IconData icon,
    Color? iconColor,
    required String title,
    required String subtitle,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.surfaceContainer,
                borderRadius: BorderRadius.circular(AppRadius.base),
              ),
              child: Icon(icon, size: 18, color: iconColor ?? AppColors.primaryContainer),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.bodyMd.c(AppColors.onSurface)),
                  Text(subtitle, style: AppText.labelSm.c(AppColors.outline)),
                ],
              ),
            ),
            trailing ?? const Icon(Icons.chevron_right_rounded, color: AppColors.outline),
          ],
        ),
      ),
    );
  }

  Widget _buildToggleRow({
    required IconData icon,
    Color? iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.surfaceContainer,
              borderRadius: BorderRadius.circular(AppRadius.base),
            ),
            child: Icon(icon, size: 18, color: iconColor ?? AppColors.tertiary),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.bodyMd.c(AppColors.onSurface)),
                Text(subtitle, style: AppText.labelSm.c(AppColors.outline)),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
