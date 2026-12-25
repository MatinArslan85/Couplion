import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/ambient_glow.dart';
import '../widgets/couplion_button.dart';
import '../widgets/couplion_mark.dart';
import '../widgets/couplion_text_field.dart';
import '../widgets/presence_indicators.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.onLoginSuccess,
    required this.onGoToSignUp,
  });

  final VoidCallback onLoginSuccess;
  final VoidCallback onGoToSignUp;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController(text: 'elena@couplion.app');
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  int _passphraseStrength = 0;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _onPasswordChanged(String val) {
    setState(() {
      if (val.isEmpty) {
        _passphraseStrength = 0;
      } else if (val.length < 6) {
        _passphraseStrength = 1;
      } else if (val.length < 10) {
        _passphraseStrength = 2;
      } else {
        _passphraseStrength = 3;
      }
    });
  }

  void _submit() {
    setState(() => _isLoading = true);
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) {
        setState(() => _isLoading = false);
        widget.onLoginSuccess();
      }
    });
  }

  void _showRecoverySheet() {
    final recoveryEmail = TextEditingController(text: _emailController.text);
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
              // Sheet Grabber Bar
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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Recover Connection',
                          style: AppText.headlineSm.c(AppColors.onSurface),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'We’ll deliver a quiet magic link to your registered email to restore entry.',
                          style: AppText.bodySm.c(AppColors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: AppColors.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              CouplionTextField(
                label: 'Your registered email',
                hint: 'name@couplion.app',
                controller: recoveryEmail,
                prefixIcon: Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: AppSpacing.md),

              CouplionButton(
                label: 'Send Private Reset Link',
                trailingIcon: Icons.send_rounded,
                onPressed: () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Link dispatched with care to your inbox.'),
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
    final (meterText, m1Color, m2Color, m3Color) = switch (_passphraseStrength) {
      1 => (
          'Gentle passphrase',
          AppColors.secondaryFixedDim,
          AppColors.surfaceContainerHighest,
          AppColors.surfaceContainerHighest,
        ),
      2 => (
          'Balanced security',
          AppColors.secondary,
          AppColors.secondary,
          AppColors.surfaceContainerHighest,
        ),
      3 => (
          'Deeply protected',
          AppColors.primaryContainer,
          AppColors.primaryContainer,
          AppColors.primaryContainer,
        ),
      _ => (
          'End-to-end encrypted',
          AppColors.surfaceContainerHighest,
          AppColors.surfaceContainerHighest,
          AppColors.surfaceContainerHighest,
        ),
    };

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
              // Top ambient glow & mark
              const Center(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AmbientGlow(
                      size: 100,
                      color: AppColors.secondaryContainer,
                      opacity: 0.4,
                    ),
                    CouplionMark(width: 80, spec: RingMarkSpec.brand),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),

              Text(
                'Welcome back.',
                textAlign: TextAlign.center,
                style: AppText.displayLgMobile.c(AppColors.onSurface).semi,
              ),
              const SizedBox(height: 4),
              Text(
                'Return to your private sanctuary.',
                textAlign: TextAlign.center,
                style: AppText.bodyMd.c(AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.md),

              // Partner Presence Peek Badge
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    boxShadow: AppShadows.level1,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const PingDot(
                        size: 8,
                        color: AppColors.secondary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        'Liam left a gentle note 18m ago',
                        style: AppText.labelSm.c(AppColors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Form fields
              CouplionTextField(
                label: 'Shared or Personal Email',
                hint: 'name@couplion.app',
                controller: _emailController,
                prefixIcon: Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: AppSpacing.md),

              CouplionTextField(
                label: 'Passphrase',
                hint: '••••••••••••',
                controller: _passwordController,
                obscureText: _obscurePassword,
                prefixIcon: Icons.lock_open_rounded,
                labelTrailing: GestureDetector(
                  onTap: _showRecoverySheet,
                  child: Text(
                    'Forgot passphrase?',
                    style: AppText.labelMd.c(AppColors.primary).semi,
                  ),
                ),
                suffix: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    size: 20,
                    color: AppColors.outline,
                  ),
                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                ),
                onChanged: _onPasswordChanged,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 6),

              // Passphrase encryption indicator
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 14,
                          height: 4,
                          decoration: BoxDecoration(
                            color: m1Color,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          width: 14,
                          height: 4,
                          decoration: BoxDecoration(
                            color: m2Color,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          width: 14,
                          height: 4,
                          decoration: BoxDecoration(
                            color: m3Color,
                            borderRadius: BorderRadius.circular(AppRadius.full),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          meterText,
                          style: AppText.labelSm.c(AppColors.outline),
                        ),
                      ],
                    ),
                    const Icon(
                      Icons.verified_user_rounded,
                      size: 16,
                      color: AppColors.outline,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Submit Button
              CouplionButton(
                label: 'Enter Sanctuary',
                trailingIcon: Icons.favorite_rounded,
                loading: _isLoading,
                onPressed: _submit,
                height: 54,
                radius: AppRadius.input,
              ),
              const SizedBox(height: AppSpacing.lg),

              // Editorial Divider
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 1,
                      color: AppColors.surfaceContainerHigh,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    child: Text(
                      'OR CONTINUE WITH',
                      style: AppText.labelSm.c(AppColors.outline).tracking(1.0),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 1,
                      color: AppColors.surfaceContainerHigh,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Social Auth Buttons (Apple & Google)
              Row(
                children: [
                  Expanded(
                    child: CouplionButton(
                      label: 'Apple',
                      onPressed: widget.onLoginSuccess,
                      variant: CouplionButtonVariant.light,
                      leading: const Icon(Icons.apple_rounded, size: 20, color: AppColors.onSurface),
                      height: 48,
                      radius: AppRadius.input,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: CouplionButton(
                      label: 'Google',
                      onPressed: widget.onLoginSuccess,
                      variant: CouplionButtonVariant.light,
                      leading: _buildGoogleGLogo(),
                      height: 48,
                      radius: AppRadius.input,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // Shared Memory Capsule Teaser
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.secondaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(AppRadius.input),
                  border: Border.all(color: AppColors.ghostBorder),
                  boxShadow: AppShadows.level1,
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.base),
                      child: Image.asset(
                        'assets/images/login_capsule.jpg',
                        width: 48,
                        height: 48,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'TODAY IN YOUR SHARED SPACE',
                            style: AppText.labelSm
                                .c(AppColors.secondary)
                                .w(FontWeight.w600)
                                .tracking(0.5),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '“First rainy Sunday in Paris” · 2 yrs ago',
                            style: AppText.bodySm.c(AppColors.onSurface),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.auto_awesome_rounded,
                      color: AppColors.secondary,
                      size: 20,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Create Account Link
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Don’t have a shared space yet?',
                    style: AppText.bodySm.c(AppColors.onSurfaceVariant),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: widget.onGoToSignUp,
                    child: Text(
                      'Create account',
                      style: AppText.labelLg.c(AppColors.primary).semi,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGoogleGLogo() {
    return SizedBox(
      width: 18,
      height: 18,
      child: CustomPaint(painter: _GoogleLogoPainter()),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final radius = w / 2;

    final paintBlue = Paint()..color = const Color(0xFF4285F4);
    final paintRed = Paint()..color = const Color(0xFFEA4335);
    final paintYellow = Paint()..color = const Color(0xFFFBBC05);
    final paintGreen = Paint()..color = const Color(0xFF34A853);

    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawArc(rect, -0.7, 1.4, true, paintBlue);
    canvas.drawArc(rect, 0.7, 1.5, true, paintGreen);
    canvas.drawArc(rect, 2.2, 1.5, true, paintYellow);
    canvas.drawArc(rect, 3.7, 1.8, true, paintRed);

    canvas.drawCircle(center, radius * 0.58, Paint()..color = Colors.white);

    canvas.drawRect(
      Rect.fromLTRB(center.dx, center.dy - radius * 0.22, w, center.dy + radius * 0.22),
      paintBlue,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
