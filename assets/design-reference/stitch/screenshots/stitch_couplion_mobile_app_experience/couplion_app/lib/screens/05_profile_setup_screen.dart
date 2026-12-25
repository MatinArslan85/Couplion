import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/couplion_button.dart';
import '../widgets/couplion_text_field.dart';

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({
    super.key,
    required this.onContinue,
  });

  final VoidCallback onContinue;

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _nameController = TextEditingController(text: 'Elena Vance');
  final _nicknameController = TextEditingController(text: 'elena');

  String _selectedMonth = 'Oct';
  String _selectedDay = '14';
  String _selectedYear = '1998';

  final _months = const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final _days = const ['01', '05', '10', '14', '20', '25', '31'];
  final _years = const ['1995', '1996', '1997', '1998', '1999', '2000', '2001'];

  @override
  void dispose() {
    _nameController.dispose();
    _nicknameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
              // Header & Step indicator
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'STEP 1 OF 2',
                    style: AppText.labelSm
                        .c(AppColors.secondary)
                        .w(FontWeight.w600)
                        .tracking(0.5),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 24,
                        height: 6,
                        decoration: BoxDecoration(
                          color: AppColors.primaryContainer,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Container(
                        width: 8,
                        height: 6,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),

              // About You Tag
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryFixed,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                  child: Text(
                    'About You',
                    style: AppText.labelMd.c(AppColors.onSecondaryFixed).semi,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),

              Text(
                'Set up your profile.',
                style: AppText.headlineLg.c(AppColors.onSurface).semi,
              ),
              const SizedBox(height: 2),
              Text(
                'Your partner will see this in your shared space.',
                style: AppText.bodyMd.c(AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.md),

              // Profile Image Upload
              Center(
                child: Column(
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // Glowing ring backdrop
                        Container(
                          width: 102,
                          height: 102,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              colors: [
                                AppColors.secondaryFixed,
                                AppColors.primaryFixed,
                                AppColors.secondaryFixedDim,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.secondaryFixed.withValues(alpha: 0.6),
                                blurRadius: 16,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.all(4),
                          child: Container(
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.surfaceContainerLow,
                              image: DecorationImage(
                                image: AssetImage('assets/images/elena.jpg'),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                        // Add photo badge
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                              boxShadow: AppShadows.level2,
                            ),
                            child: const Icon(
                              Icons.photo_camera_rounded,
                              size: 16,
                              color: AppColors.onPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Add Photo',
                      style: AppText.labelMd.c(AppColors.secondary).w(FontWeight.w500),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Full Name Field
              CouplionTextField(
                label: 'Full Name',
                hint: 'Your name',
                controller: _nameController,
                suffix: const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.secondary,
                  size: 20,
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Partner Nickname Field
              CouplionTextField(
                label: 'Partner Nickname / Handle',
                labelTrailing: Text(
                  'What they call you',
                  style: AppText.labelSm.c(AppColors.outline),
                ),
                hint: 'nickname',
                controller: _nicknameController,
                prefixText: '@',
              ),
              const SizedBox(height: AppSpacing.md),

              // Date of Birth Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Date of Birth',
                    style: AppText.labelLg.c(AppColors.onSurface).semi,
                  ),
                  Row(
                    children: [
                      const Icon(Icons.cake_outlined, size: 14, color: AppColors.secondary),
                      const SizedBox(width: 4),
                      Text(
                        'Used for milestones',
                        style: AppText.labelSm.c(AppColors.secondary),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 6),

              Row(
                children: [
                  Expanded(
                    child: CouplionDropdown<String>(
                      label: 'Month',
                      value: _selectedMonth,
                      items: _months,
                      itemLabel: (v) => v,
                      onChanged: (v) => setState(() => _selectedMonth = v),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: CouplionDropdown<String>(
                      label: 'Day',
                      value: _selectedDay,
                      items: _days,
                      itemLabel: (v) => v,
                      onChanged: (v) => setState(() => _selectedDay = v),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: CouplionDropdown<String>(
                      label: 'Year',
                      value: _selectedYear,
                      items: _years,
                      itemLabel: (v) => v,
                      onChanged: (v) => setState(() => _selectedYear = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Delight card: Private Couple Canvas
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.input),
                  border: Border.all(color: AppColors.ghostBorder),
                  boxShadow: AppShadows.level1,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: AppColors.secondaryFixed,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.favorite_rounded,
                          size: 18,
                          color: AppColors.onSecondaryFixed,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Private Couple Canvas',
                            style: AppText.labelSm.c(AppColors.onSurface).semi,
                          ),
                          Text(
                            'Shared diary, anniversaries, and lock-screen notes.',
                            style: AppText.bodySm.c(AppColors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Privacy Note
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.lock_rounded,
                    size: 14,
                    color: AppColors.outline,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Only visible to your linked partner.',
                    style: AppText.labelSm.c(AppColors.outline),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Continue Button
              CouplionButton(
                label: 'Continue to Pairing',
                onPressed: widget.onContinue,
                trailingIcon: Icons.arrow_forward_rounded,
                height: 52,
                radius: AppRadius.input,
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      ),
    );
  }
}
