import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/ambient_glow.dart';
import '../widgets/couplion_button.dart';
import '../widgets/couplion_mark.dart';
import '../widgets/couplion_text_field.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({
    super.key,
    required this.onSignUpSuccess,
    required this.onGoToLogin,
  });

  final VoidCallback onSignUpSuccess;
  final VoidCallback onGoToLogin;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _showPasswordField = false;
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleContinue() {
    if (_emailController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your email address')),
      );
      return;
    }

    if (!_showPasswordField) {
      setState(() => _showPasswordField = true);
      return;
    }

    if (_passwordController.text.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter at least 6 characters for your passphrase')),
      );
      return;
    }

    setState(() => _isLoading = true);
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) {
        setState(() => _isLoading = false);
        widget.onSignUpSuccess();
      }
    });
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
              // Top Header with living brand mark
              const Center(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AmbientGlow(
                      size: 90,
                      color: AppColors.secondaryContainer,
                      opacity: 0.35,
                    ),
                    CouplionMark(width: 56, spec: RingMarkSpec.rose),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),

              Text(
                'Create your account.',
                textAlign: TextAlign.center,
                style: AppText.headlineLg.c(AppColors.onSurface).semi,
              ),
              const SizedBox(height: 4),
              Text(
                'Start building your private couple sanctuary.',
                textAlign: TextAlign.center,
                style: AppText.bodyMd.c(AppColors.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.md),

              // End-to-end Privacy Ribbon
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    border: Border.all(color: AppColors.ghostBorder),
                    boxShadow: AppShadows.level1,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.lock_rounded,
                        size: 15,
                        color: AppColors.tertiary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'End-to-end private between you and your partner.',
                        style: AppText.labelSm.c(AppColors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Apple SSO Button
              CouplionButton(
                label: 'Continue with Apple',
                onPressed: widget.onSignUpSuccess,
                variant: CouplionButtonVariant.dark,
                leading: const Icon(Icons.apple_rounded, size: 22, color: Colors.white),
                height: 50,
                radius: AppRadius.input,
              ),
              const SizedBox(height: AppSpacing.sm),

              // Google SSO Button
              CouplionButton(
                label: 'Continue with Google',
                onPressed: widget.onSignUpSuccess,
                variant: CouplionButtonVariant.light,
                leading: _buildGoogleGLogo(),
                height: 50,
                radius: AppRadius.input,
              ),
              const SizedBox(height: AppSpacing.lg),

              // Soft Editorial Divider
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 1,
                      color: AppColors.outlineVariant.withValues(alpha: 0.35),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    child: Text(
                      'OR CONTINUE WITH EMAIL',
                      style: AppText.labelSm
                          .c(AppColors.onSurfaceVariant.withValues(alpha: 0.8))
                          .tracking(1.0),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 1,
                      color: AppColors.outlineVariant.withValues(alpha: 0.35),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Email Field
              CouplionTextField(
                label: 'Email address',
                hint: 'your.name@example.com',
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                prefixIcon: Icons.mail_outline_rounded,
                textInputAction: _showPasswordField ? TextInputAction.next : TextInputAction.done,
                onSubmitted: (_) => _handleContinue(),
              ),

              // Password field (Reveals smoothly)
              AnimatedCrossFade(
                firstChild: const SizedBox(height: 0),
                secondChild: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: CouplionTextField(
                    label: 'Create password',
                    hint: 'At least 8 tender characters',
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    prefixIcon: Icons.lock_outline_rounded,
                    suffix: IconButton(
                      icon: Icon(
                        _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                        size: 20,
                        color: AppColors.outline,
                      ),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _handleContinue(),
                  ),
                ),
                crossFadeState:
                    _showPasswordField ? CrossFadeState.showSecond : CrossFadeState.showFirst,
                duration: AppDurations.medium,
              ),
              const SizedBox(height: AppSpacing.md),

              // Submit Action
              CouplionButton(
                label: _showPasswordField ? 'Create Sanctuary Account' : 'Continue with Email',
                onPressed: _handleContinue,
                loading: _isLoading,
                trailingIcon: Icons.arrow_forward_rounded,
                height: 50,
                radius: AppRadius.input,
              ),
              const SizedBox(height: AppSpacing.lg),

              // Delight card: Just for the two of you
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.input),
                  border: Border.all(color: AppColors.ghostBorder),
                  boxShadow: AppShadows.level1,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                        color: AppColors.secondaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.favorite_rounded,
                          size: 18,
                          color: AppColors.onSecondaryContainer,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Just for the two of you',
                            style: AppText.labelMd.c(AppColors.onSurface).semi,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Once created, you will receive an invitation link to sync intimately with your partner’s phone.',
                            style: AppText.bodySm.c(AppColors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Terms and Login Links
              Center(
                child: Text(
                  'By continuing, you agree to our Terms of Service and Privacy Policy.',
                  textAlign: TextAlign.center,
                  style: AppText.bodySm.c(AppColors.onSurfaceVariant),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Already have an account?',
                    style: AppText.bodyMd.c(AppColors.onSurfaceVariant),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: widget.onGoToLogin,
                    child: Text(
                      'Log in',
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
      width: 20,
      height: 20,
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

    // Approximate Google 4-color arcs
    canvas.drawArc(rect, -0.7, 1.4, true, paintBlue);
    canvas.drawArc(rect, 0.7, 1.5, true, paintGreen);
    canvas.drawArc(rect, 2.2, 1.5, true, paintYellow);
    canvas.drawArc(rect, 3.7, 1.8, true, paintRed);

    // Center cutout
    canvas.drawCircle(center, radius * 0.58, Paint()..color = Colors.white);

    // Bar
    canvas.drawRect(
      Rect.fromLTRB(center.dx, center.dy - radius * 0.22, w, center.dy + radius * 0.22),
      paintBlue,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
