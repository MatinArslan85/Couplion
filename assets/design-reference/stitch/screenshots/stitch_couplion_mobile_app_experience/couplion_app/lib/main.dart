import 'dart:math' as math;
import 'package:flutter/material.dart';

import 'screens/01_splash_screen.dart';
import 'screens/02_onboarding_screen.dart';
import 'screens/03_signup_screen.dart';
import 'screens/04_login_screen.dart';
import 'screens/05_profile_setup_screen.dart';
import 'screens/06_partner_invitation_screen.dart';
import 'screens/07_pairing_confirmation_screen.dart';
import 'screens/main_shell_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/couplion_bottom_nav.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CouplionApp());
}

enum AppFlowScreen {
  splash('01 Splash Screen'),
  onboarding('02 Onboarding'),
  signUp('03 Sign Up'),
  login('04 Login'),
  profileSetup('05 Profile Setup'),
  partnerInvitation('06 Partner Invitation'),
  pairingConfirmation('07 Pairing Confirmation'),
  homeDashboard('08 Home Dashboard'),
  chat('09 Chat'),
  together('10 Together'),
  memories('11 Memories'),
  profile('12 Profile');

  const AppFlowScreen(this.displayName);
  final String displayName;
}

class CouplionApp extends StatelessWidget {
  const CouplionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Couplion',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const CouplionNavigationRoot(),
    );
  }
}

class CouplionNavigationRoot extends StatefulWidget {
  const CouplionNavigationRoot({super.key});

  @override
  State<CouplionNavigationRoot> createState() => _CouplionNavigationRootState();
}

class _CouplionNavigationRootState extends State<CouplionNavigationRoot> {
  AppFlowScreen _currentScreen = AppFlowScreen.splash;
  CouplionTab _activeShellTab = CouplionTab.home;
  bool _forcePhoneFrame = true;

  void _navigateTo(AppFlowScreen screen, [CouplionTab tab = CouplionTab.home]) {
    setState(() {
      _currentScreen = screen;
      _activeShellTab = tab;
    });
  }

  void _showScreenSwitcherSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.margin,
            vertical: AppSpacing.md,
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Couplion Screen Navigator',
                    style: AppText.headlineSm.c(AppColors.primary).semi,
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: AppColors.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Jump directly to any completed screen in the experience:',
                style: AppText.bodySm.c(AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.sm),
              const Divider(color: AppColors.ghostBorder),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.55,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: AppFlowScreen.values.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, color: AppColors.surfaceContainer),
                  itemBuilder: (context, index) {
                    final s = AppFlowScreen.values[index];
                    final isCurrent = s == _currentScreen;

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      dense: true,
                      leading: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: isCurrent ? AppColors.primaryContainer : AppColors.surfaceContainerLow,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '${index + 1}',
                            style: AppText.labelSm.c(isCurrent ? Colors.white : AppColors.primary).semi,
                          ),
                        ),
                      ),
                      title: Text(
                        s.displayName,
                        style: AppText.bodyMd.c(isCurrent ? AppColors.primary : AppColors.onSurface).copyWith(
                          fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                      trailing: isCurrent
                          ? const Icon(Icons.check_rounded, color: AppColors.primary, size: 20)
                          : const Icon(Icons.chevron_right_rounded, color: AppColors.outline, size: 18),
                      onTap: () {
                        Navigator.pop(context);
                        switch (s) {
                          case AppFlowScreen.homeDashboard:
                            _navigateTo(s, CouplionTab.home);
                            break;
                          case AppFlowScreen.chat:
                            _navigateTo(s, CouplionTab.chat);
                            break;
                          case AppFlowScreen.together:
                            _navigateTo(s, CouplionTab.together);
                            break;
                          case AppFlowScreen.memories:
                            _navigateTo(s, CouplionTab.memories);
                            break;
                          case AppFlowScreen.profile:
                            _navigateTo(s, CouplionTab.profile);
                            break;
                          default:
                            _navigateTo(s);
                            break;
                        }
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget activeWidget;

    switch (_currentScreen) {
      case AppFlowScreen.splash:
        activeWidget = SplashScreen(
          onEnter: () => _navigateTo(AppFlowScreen.onboarding),
        );
        break;

      case AppFlowScreen.onboarding:
        activeWidget = OnboardingScreen(
          onFinish: () => _navigateTo(AppFlowScreen.signUp),
          onSkip: () => _navigateTo(AppFlowScreen.signUp),
        );
        break;

      case AppFlowScreen.signUp:
        activeWidget = SignUpScreen(
          onSignUpSuccess: () => _navigateTo(AppFlowScreen.profileSetup),
          onGoToLogin: () => _navigateTo(AppFlowScreen.login),
        );
        break;

      case AppFlowScreen.login:
        activeWidget = LoginScreen(
          onLoginSuccess: () => _navigateTo(AppFlowScreen.homeDashboard, CouplionTab.home),
          onGoToSignUp: () => _navigateTo(AppFlowScreen.signUp),
        );
        break;

      case AppFlowScreen.profileSetup:
        activeWidget = ProfileSetupScreen(
          onContinue: () => _navigateTo(AppFlowScreen.partnerInvitation),
        );
        break;

      case AppFlowScreen.partnerInvitation:
        activeWidget = PartnerInvitationScreen(
          onPaired: () => _navigateTo(AppFlowScreen.pairingConfirmation),
        );
        break;

      case AppFlowScreen.pairingConfirmation:
        activeWidget = PairingConfirmationScreen(
          onEnterSanctuary: () => _navigateTo(AppFlowScreen.homeDashboard, CouplionTab.home),
        );
        break;

      case AppFlowScreen.homeDashboard:
      case AppFlowScreen.chat:
      case AppFlowScreen.together:
      case AppFlowScreen.memories:
      case AppFlowScreen.profile:
        activeWidget = MainShellScreen(
          initialTab: _activeShellTab,
          onSignOut: () => _navigateTo(AppFlowScreen.splash),
        );
        break;
    }

    final screenContent = Stack(
      children: [
        activeWidget,

        // Floating Screen Navigator Pill (for instant access to all screens)
        Positioned(
          bottom: 16,
          right: 16,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _showScreenSwitcherSheet,
              borderRadius: BorderRadius.circular(AppRadius.full),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  boxShadow: AppShadows.primaryGlow,
                  border: Border.all(color: AppColors.surface.withValues(alpha: 0.2)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.layers_rounded,
                      color: AppColors.onPrimary,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Screens',
                      style: AppText.labelSm.c(AppColors.onPrimary).semi,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );

    final mediaQuery = MediaQuery.of(context);
    final isDesktopWidth = mediaQuery.size.width > 540;

    if (!isDesktopWidth || !_forcePhoneFrame) {
      return Stack(
        children: [
          screenContent,
          if (isDesktopWidth)
            Positioned(
              top: 16,
              right: 16,
              child: FloatingActionButton.extended(
                heroTag: 'mobile_frame_toggle',
                onPressed: () => setState(() => _forcePhoneFrame = true),
                backgroundColor: AppColors.surfaceContainerHigh,
                icon: const Icon(Icons.phone_iphone_rounded, color: AppColors.primary),
                label: Text('Phone Frame', style: AppText.labelSm.c(AppColors.onSurface)),
              ),
            ),
        ],
      );
    }

    const phoneWidth = 393.0;
    final phoneHeight = math.min(mediaQuery.size.height - 48, 852.0);

    return Scaffold(
      backgroundColor: const Color(0xFF13090B),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Top luxury control bar on desktop
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    border: Border.all(color: AppColors.softGold.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.phone_iphone_rounded, color: AppColors.softGold, size: 16),
                      const SizedBox(width: 8),
                      Text(
                        'Couplion • Mobile Simulator (iPhone 16 Pro)',
                        style: AppText.labelSm.c(Colors.white.withValues(alpha: 0.9)).semi,
                      ),
                      const SizedBox(width: 14),
                      InkWell(
                        onTap: () => setState(() => _forcePhoneFrame = false),
                        borderRadius: BorderRadius.circular(AppRadius.full),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          ),
                          child: Text(
                            'Full Width',
                            style: AppText.labelSm.c(Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Realistic Phone Mockup Device
              Container(
                width: phoneWidth,
                height: phoneHeight,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(52),
                  border: Border.all(
                    color: const Color(0xFF2E2326),
                    width: 8,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.7),
                      blurRadius: 40,
                      spreadRadius: 8,
                      offset: const Offset(0, 16),
                    ),
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.25),
                      blurRadius: 60,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(44),
                  child: Stack(
                    children: [
                      // Screen content with overridden MediaQuery (phone dimensions)
                      Positioned.fill(
                        child: MediaQuery(
                          data: mediaQuery.copyWith(
                            size: Size(phoneWidth, phoneHeight),
                            padding: const EdgeInsets.only(top: 48, bottom: 24),
                            viewPadding: const EdgeInsets.only(top: 48, bottom: 24),
                          ),
                          child: screenContent,
                        ),
                      ),

                      // Dynamic Island cutout
                      Positioned(
                        top: 10,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Container(
                            width: 114,
                            height: 28,
                            decoration: BoxDecoration(
                              color: Colors.black,
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ),

                      // Home Indicator Bar
                      Positioned(
                        bottom: 6,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Container(
                            width: 128,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.3),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
