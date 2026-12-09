import 'dart:async' show unawaited;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:styleai/core/constants/app_colors.dart';
import 'package:styleai/core/constants/app_constants.dart';
import 'package:styleai/core/constants/app_text_styles.dart';
import 'package:styleai/core/routes/app_routes.dart';
import 'package:styleai/core/theme/app_theme.dart';
import 'package:styleai/features/auth/widgets/auth_widgets.dart';
import 'package:styleai/models/user_model.dart';
import 'package:styleai/providers/app_state_provider.dart';
import 'package:styleai/services/notification_service.dart';
import 'package:styleai/services/api_service.dart';
import 'package:styleai/services/auth_service.dart';
import 'package:styleai/services/firestore_service.dart';
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey            = GlobalKey<FormState>();
  final _emailController    = TextEditingController();
  final _passwordController = TextEditingController();
  bool  _obscurePassword    = true;
  bool  _isLoading          = false;

  late AnimationController _animController;
  late Animation<double>   _fadeAnim;
  late Animation<double>   _slideAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
        vsync: this, duration: AppDurations.slow);
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _slideAnim = Tween<double>(begin: 40.0, end: 0.0).animate(
        CurvedAnimation(
            parent: _animController, curve: Curves.easeOutCubic));
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSignIn() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      // ── Firebase sign in ──
      final firebaseUser = await AuthService.signIn(
        email:    _emailController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;

      // ── Load profile from Firestore ──
      // Wrap in its own try/catch — a Firestore permission or network error
      // must not block login; the user can still enter the app with an
      // empty profile and complete it on the next screen.
      Map<String, dynamic>? profile;
      try {
        profile = await FirestoreService.getUserProfile(firebaseUser.uid);
      } catch (_) {
        // non-fatal: proceed with empty profile
      }
      if (!mounted) return;

      // Always use the Firebase Auth uid/email — the Firestore doc may
      // have been written by the backend (photo upload) without those fields.
      final userModel = UserModel.fromMap({
        ...?profile,
        'uid':   firebaseUser.uid,
        'email': firebaseUser.email ?? profile?['email'] ?? _emailController.text.trim(),
      });

      final appState = context.read<AppStateProvider>();
      appState.setUser(userModel);
      await appState.loadFromFirestore(firebaseUser.uid);
      if (!mounted) return;
      // Request notification permission after login (fire-and-forget)
      unawaited(NotificationService.requestPermission());

      setState(() => _isLoading = false);
      AppRoutes.pushAndClearStack(
        context,
        userModel.isProfileComplete ? AppRoutes.main : AppRoutes.completeProfile,
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.message),
        backgroundColor: Colors.red.shade700,
      ));
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Sign in failed. Please try again.'),
        backgroundColor: Colors.red,
      ));
    }
  }

  Future<void> _handleForgotPassword() async {
    final emailController = TextEditingController(
      text: _emailController.text.trim(),
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Password'),
        content: TextField(
          controller: emailController,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Email address',
            hintText:  'Enter your email',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send Link'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final email = emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a valid email address.')),
        );
      }
      return;
    }

    // ── Check if the email is actually registered ─────────────────────────
    // Firebase's sendPasswordResetEmail silently succeeds even for unknown
    // emails in newer SDK versions, so we verify via our backend first.
    final exists = await ApiService.isEmailTaken(email);
    if (!mounted) return;
    if (!exists) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('No account found with this email address.'),
        backgroundColor: Colors.red,
      ));
      return;
    }

    try {
      await AuthService.sendPasswordResetEmail(email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Password reset email sent to $email'),
          backgroundColor: Colors.green.shade700,
        ));
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(e.message),
          backgroundColor: Colors.red.shade700,
        ));
      }
    }
  }

  void _handleGuest() {
    context.read<AppStateProvider>().setUser(UserModel.guest());
    AppRoutes.pushAndClearStack(context, AppRoutes.main);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: isDark
              ? AppColors.darkBackgroundGradient
              : AppColors.lightBackgroundGradient,
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _animController,
            builder: (context, child) => Opacity(
              opacity: _fadeAnim.value,
              child: Transform.translate(
                  offset: Offset(0, _slideAnim.value), child: child),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenHorizontal,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: MediaQuery.of(context).size.height,
                ),
                child: IntrinsicHeight(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        AuthLogo(isDark: isDark),
                        const SizedBox(height: AppSpacing.xxl),
                        _buildHeader(isDark),
                        const SizedBox(height: AppSpacing.xxl),
                        AuthTextField(
                          controller:   _emailController,
                          hint:         AppStrings.emailHint,
                          label:        'Email',
                          icon:         Icons.email_outlined,
                          isDark:       isDark,
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Enter your email';
                            if (!v.contains('@')) return 'Enter a valid email';
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        AuthTextField(
                          controller:  _passwordController,
                          hint:        AppStrings.passwordHint,
                          label:       'Password',
                          icon:        Icons.lock_outline_rounded,
                          isDark:      isDark,
                          obscureText: _obscurePassword,
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lightTextMuted,
                              size: AppSizes.iconSm,
                            ),
                            onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword),
                          ),
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Enter your password';
                            if (v.length < AppConstants.passwordMinLength) {
                              return 'Min ${AppConstants.passwordMinLength} characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _handleForgotPassword,
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(
                              AppStrings.forgotPassword,
                              style: AppTextStyles.dark.labelMedium.copyWith(
                                color: isDark
                                    ? AppColors.primaryBlueLight
                                    : AppColors.primaryBlue,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xxl),
                        PrimaryAuthButton(
                          label:     AppStrings.signIn,
                          isLoading: _isLoading,
                          onTap:     _handleSignIn,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        GuestButton(isDark: isDark, onTap: _handleGuest),
                        const SizedBox(height: AppSpacing.xxl),
                        AuthSwitchLink(
                          message:     "Don't have an account?",
                          actionLabel: AppStrings.signUp,
                          isDark:      isDark,
                          onTap: () => AppRoutes.pushReplacement(
                              context, AppRoutes.register),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isDark) => Column(children: [
        Text(AppStrings.welcomeTitle,
            style: AppTextStyles.dark.headlineSmall.copyWith(
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            )),
        const SizedBox(height: AppSpacing.sm),
        Text(AppStrings.signInSubtitle,
            style: AppTextStyles.dark.bodyMedium.copyWith(
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            )),
      ]);
}