import 'dart:ui';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'couplion_mark.dart';

/// App Header per design specs:
/// - Couplion Monogram + Wordmark on the left
/// - Current tab chip badge + User avatar with green active status dot on the right
/// - Backdrop blur with frosted glass effect over surface
class CouplionHeader extends StatelessWidget implements PreferredSizeWidget {
  const CouplionHeader({
    super.key,
    required this.title,
    this.avatarAsset = 'assets/images/elena.jpg',
    this.isOnline = true,
    this.onAvatarTap,
  });

  final String title;
  final String avatarAsset;
  final bool isOnline;
  final VoidCallback? onAvatarTap;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          height: preferredSize.height + topPadding,
          padding: EdgeInsets.only(
            top: topPadding,
            left: AppSpacing.margin,
            right: AppSpacing.margin,
          ),
          decoration: BoxDecoration(
            color: AppColors.surface.withValues(alpha: 0.85),
            border: const Border(
              bottom: BorderSide(color: AppColors.ghostBorder),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0A6F3448),
                offset: Offset(0, 2),
                blurRadius: 12,
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Logo + Wordmark
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CouplionMark(width: 32, spec: RingMarkSpec.brand),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    'Couplion',
                    style: AppText.headlineSm.c(AppColors.primary).semi,
                  ),
                ],
              ),
              // Right: Tab Badge + Avatar
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryFixed.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Text(
                      title,
                      style: AppText.labelLg.c(AppColors.primaryContainer),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  GestureDetector(
                    onTap: onAvatarTap,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.primaryContainer.withValues(alpha: 0.2),
                              width: 2,
                            ),
                            image: DecorationImage(
                              image: AssetImage(avatarAsset),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        if (isOnline)
                          Positioned(
                            bottom: -1,
                            right: -1,
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: AppColors.tertiaryContainer,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.surface,
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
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
