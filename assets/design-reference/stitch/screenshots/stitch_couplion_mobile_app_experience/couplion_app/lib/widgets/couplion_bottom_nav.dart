import 'dart:ui';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum CouplionTab {
  home(Icons.favorite_rounded, Icons.favorite_border_rounded, 'Home'),
  chat(Icons.chat_bubble_rounded, Icons.chat_bubble_outline_rounded, 'Chat'),
  together(Icons.auto_awesome_rounded, Icons.auto_awesome_outlined, 'Together'),
  memories(Icons.photo_library_rounded, Icons.photo_library_outlined, 'Memories'),
  profile(Icons.group_rounded, Icons.group_outlined, 'Profile');

  const CouplionTab(this.activeIcon, this.inactiveIcon, this.label);
  final IconData activeIcon;
  final IconData inactiveIcon;
  final String label;
}

/// Floating translucent bottom navigation bar with backdrop blur
/// and soft candlelit ambient shadow.
class CouplionBottomNav extends StatelessWidget {
  const CouplionBottomNav({
    super.key,
    required this.currentTab,
    required this.onTabSelected,
  });

  final CouplionTab currentTab;
  final ValueChanged<CouplionTab> onTabSelected;

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLowest.withValues(alpha: 0.88),
            border: const Border(
              top: BorderSide(color: AppColors.ghostBorder),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0F6F3448),
                offset: Offset(0, -4),
                blurRadius: 24,
              ),
            ],
          ),
          padding: EdgeInsets.only(
            bottom: bottomPadding > 0 ? bottomPadding : AppSpacing.xs,
            top: AppSpacing.xs,
          ),
          child: SizedBox(
            height: 60,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: CouplionTab.values.map((tab) {
                final isSelected = tab == currentTab;
                final color = isSelected ? AppColors.primaryContainer : AppColors.outline;

                return Expanded(
                  child: InkWell(
                    onTap: () => onTabSelected(tab),
                    splashColor: AppColors.secondaryFixed.withValues(alpha: 0.3),
                    highlightColor: Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.base),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedSwitcher(
                          duration: AppDurations.fast,
                          child: Icon(
                            isSelected ? tab.activeIcon : tab.inactiveIcon,
                            key: ValueKey('${tab.name}_$isSelected'),
                            color: color,
                            size: 24,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          tab.label,
                          style: AppText.labelSm.c(color).copyWith(
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}
