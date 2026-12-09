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
import 'package:styleai/services/api_service.dart';
import 'package:styleai/services/auth_service.dart';
import 'package:styleai/services/firestore_service.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with SingleTickerProviderStateMixin {
  final _formKey            = GlobalKey<FormState>();
  final _emailController    = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController  = TextEditingController();
  final _emailFocusNode     = FocusNode();
  bool  _obscurePassword    = true;
  bool  _obscureConfirm     = true;
  bool  _isLoading          = false;
  bool  _emailChecking      = false;   // spinner while checking
  bool  _emailAvailable     = false;   // green tick after a clean check
  String? _emailTakenError;            // inline error if email is taken

  late AnimationController _animController;
  late Animation<double>   _fadeAnim;
  late Animation<double>   _slideAnim;

  @override
  void initState() {
    super.initState();
    // Clear the error as soon as the user edits the email
    _emailController.addListener(_onEmailTextChanged);
    // Check email availability when the user leaves the email field
    _emailFocusNode.addListener(_onEmailFocusChange);

    _animController = AnimationController(
        vsync: this, duration: AppDurations.slow);
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _slideAnim = Tween<double>(begin: 40.0, end: 0.0).animate(
        CurvedAnimation(
            parent: _animController, curve: Curves.easeOutCubic));
    _animController.forward();
  }

  /// Fires on every keystroke in the email field.
  /// Resets any previous check result so the error disappears while editing.
  void _onEmailTextChanged() {
    if (_emailTakenError != null || _emailAvailable) {
      // Just setState — the custom error widget below the email field will
      // disappear. We deliberately do NOT call validate() here so we don't
      // trigger "Enter a password" on the still-empty password fields.
      setState(() {
        _emailTakenError = null;
        _emailAvailable  = false;
      });
    }
  }

  /// Fires every time the email field gains or loses focus.
  /// When it loses focus we check whether the email is already taken.
  void _onEmailFocusChange() {
    if (_emailFocusNode.hasFocus) return; // gained focus — nothing to do

    final email = _emailController.text.trim();
    // Skip check if the email is empty or clearly invalid
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) return;

    _checkEmailAvailability(email);
  }

  Future<void> _checkEmailAvailability(String email) async {
    if (!mounted) return;
    setState(() {
      _emailChecking   = true;
      _emailTakenError = null;
    });

    final taken = await ApiService.isEmailTaken(email);

    if (!mounted) return;
    setState(() {
      _emailChecking   = false;
      _emailTakenError = taken
          ? 'This email is already registered. Sign in instead.'
          : null;
      _emailAvailable  = !taken;
    });

    // The email-taken error is shown via a custom widget (not form validate),
    // so we never call validate() here — that would trigger password errors.
  }

  @override
  void dispose() {
    _emailController.removeListener(_onEmailTextChanged);
    _emailFocusNode.removeListener(_onEmailFocusChange);
    _emailFocusNode.dispose();
    _animController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _handleCreateAccount() async {
    // Block submission if email is known to be taken
    if (_emailTakenError != null || _emailChecking) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      // ── Firebase sign up ──
      final firebaseUser = await AuthService.signUp(
        email:    _emailController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;

      // ── Create local user model ──
      final userModel = UserModel.fromRegistration(
        uid:   firebaseUser.uid,
        email: firebaseUser.email ?? _emailController.text.trim(),
      );
      context.read<AppStateProvider>().setUser(userModel);

      // ── Seed the Firestore document with uid + email immediately ──
      // This ensures the doc exists before the backend's face/body upload
      // endpoints write photo URLs into it (they use merge:true, so the
      // uid/email fields we write here are preserved).
      try {
        await FirestoreService.saveUserProfile(
          firebaseUser.uid,
          userModel.toMap(),
        );
      } catch (_) {
        // Non-fatal — profile will be saved when user completes setup
      }

      if (!mounted) return;
      setState(() => _isLoading = false);
      AppRoutes.pushAndClearStack(context, AppRoutes.completeProfile);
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
        content: Text('Registration failed. Please try again.'),
        backgroundColor: Colors.red,
      ));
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

                        // Email
                        AuthTextField(
                          controller:   _emailController,
                          hint:         AppStrings.emailHint,
                          label:        'Email',
                          icon:         Icons.email_outlined,
                          isDark:       isDark,
                          keyboardType: TextInputType.emailAddress,
                          focusNode:    _emailFocusNode,
                          suffixIcon: _emailChecking
                              ? const Padding(
                                  padding: EdgeInsets.all(12),
                                  child: SizedBox(
                                    width: 20, height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.primaryBlue,
                                    ),
                                  ),
                                )
                              : _emailAvailable
                                  ? const Icon(Icons.check_circle_rounded,
                                      color: AppColors.success, size: 20)
                                  : null,
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Enter your email';
                            if (!v.contains('@')) return 'Enter a valid email';
                            return null;
                          },
                        ),
                        // Email-taken error — standalone widget, never triggers
                        // validation on password fields
                        if (_emailTakenError != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6, left: 12),
                            child: Row(children: [
                              const Icon(Icons.error_outline_rounded,
                                  size: 14, color: AppColors.error),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  _emailTakenError!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.error,
                                  ),
                                ),
                              ),
                            ]),
                          ),
                        const SizedBox(height: AppSpacing.lg),

                        // Password
                        AuthTextField(
                          controller:  _passwordController,
                          hint:        AppStrings.passwordHint,
                          label:       'Password',
                          icon:        Icons.lock_outline_rounded,
                          isDark:      isDark,
                          obscureText: _obscurePassword,
                          enabled:     _emailTakenError == null,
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
                            if (_emailTakenError != null) return null;
                            if (v == null || v.isEmpty) return 'Enter a password';
                            if (v.length < AppConstants.passwordMinLength) {
                              return 'Min ${AppConstants.passwordMinLength} characters';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Confirm Password
                        AuthTextField(
                          controller:  _confirmController,
                          hint:        AppStrings.passwordHint,
                          label:       AppStrings.confirmPassword,
                          icon:        Icons.lock_outline_rounded,
                          isDark:      isDark,
                          obscureText: _obscureConfirm,
                          enabled:     _emailTakenError == null,
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureConfirm
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lightTextMuted,
                              size: AppSizes.iconSm,
                            ),
                            onPressed: () => setState(
                                () => _obscureConfirm = !_obscureConfirm),
                          ),
                          validator: (v) {
                            if (_emailTakenError != null) return null;
                            if (v == null || v.isEmpty) return 'Confirm your password';
                            if (v != _passwordController.text) {
                              return 'Passwords do not match';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.xxl),

                        PrimaryAuthButton(
                          label:     AppStrings.createAccount,
                          isLoading: _isLoading,
                          onTap:     _handleCreateAccount,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        GuestButton(isDark: isDark, onTap: _handleGuest),
                        const SizedBox(height: AppSpacing.xxl),

                        AuthSwitchLink(
                          message:     'Already have an account?',
                          actionLabel: AppStrings.signIn,
                          isDark:      isDark,
                          onTap: () => AppRoutes.pushReplacement(
                              context, AppRoutes.login),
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
        Text(AppStrings.signUpSubtitle,
            style: AppTextStyles.dark.bodyMedium.copyWith(
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            )),
      ]);
}