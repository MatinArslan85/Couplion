import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/couplion_app_bar.dart';
import '../widgets/couplion_bottom_nav.dart';
import '08_home_dashboard_screen.dart';
import '09_chat_screen.dart';
import '10_together_screen.dart';
import '11_memories_screen.dart';
import '12_profile_screen.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({
    super.key,
    required this.onSignOut,
    this.initialTab = CouplionTab.home,
  });

  final VoidCallback onSignOut;
  final CouplionTab initialTab;

  @override
  State<MainShellScreen> createState() => MainShellScreenState();
}

class MainShellScreenState extends State<MainShellScreen> {
  late CouplionTab _currentTab = widget.initialTab;

  void selectTab(CouplionTab tab) {
    setState(() => _currentTab = tab);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: CouplionHeader(
        title: _currentTab.label,
        onAvatarTap: () => setState(() => _currentTab = CouplionTab.profile),
      ),
      body: AnimatedSwitcher(
        duration: AppDurations.fast,
        child: switch (_currentTab) {
          CouplionTab.home => HomeDashboardScreen(
              key: const ValueKey('home'),
              onNavigateToChat: () => setState(() => _currentTab = CouplionTab.chat),
              onNavigateToMemories: () => setState(() => _currentTab = CouplionTab.memories),
            ),
          CouplionTab.chat => const ChatScreen(key: ValueKey('chat')),
          CouplionTab.together => const TogetherScreen(key: ValueKey('together')),
          CouplionTab.memories => const MemoriesScreen(key: ValueKey('memories')),
          CouplionTab.profile => ProfileScreen(
              key: const ValueKey('profile'),
              onSignOut: widget.onSignOut,
            ),
        },
      ),
      bottomNavigationBar: CouplionBottomNav(
        currentTab: _currentTab,
        onTabSelected: (tab) => setState(() => _currentTab = tab),
      ),
    );
  }
}
