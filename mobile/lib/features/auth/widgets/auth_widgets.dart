import 'package:flutter/material.dart';
import 'package:styleai/core/constants/app_colors.dart';
import 'package:styleai/core/constants/app_constants.dart';
import 'package:styleai/core/constants/app_text_styles.dart';

/// StyleAI — Shared Auth Widgets
/// Reusable widgets used by LoginScreen and RegisterScreen.

// ─────────────────────────────────────────────
// 🔵 PRIMARY GRADIENT BUTTON
// ─────────────────────────────────────────────
class PrimaryAuthButton extends StatelessWidget {
  const PrimaryAuthButton({
    super.key,
    required this.label,
    required this.isLoading,
    required this.onTap,
  });

  final String       label;
  final bool         isLoading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: isLoading ? null : onTap,
      child: Container(
        width:  double.infinity,
        height: AppSizes.buttonHeightMd,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.primaryBlueBright, AppColors.primaryBlueDark],
            begin:  Alignment.topLeft,
            end:    Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(AppRadius.button),
          boxShadow: [
            BoxShadow(
              color:       AppColors.primaryBlue.withOpacity(0.4),
              blurRadius:  16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Center(
          child: isLoading
              ? const SizedBox(
                  width:  22,
                  height: 22,
                  child: CircularProgressIndicator(
                    color:       Colors.white,
                    strokeWidth: 2.5,
                  ),
                )
              : Text(
                  label,
                  style: AppTextStyles.dark.button.copyWith(
                    color: Colors.white,
                  ),
                ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// 📝 AUTH TEXT FIELD
// ─────────────────────────────────────────────
class AuthTextField extends StatelessWidget {
  const AuthTextField({
    super.key,
    required this.controller,
    required this.hint,
    required this.label,
    required this.icon,
    required this.isDark,
    this.obscureText   = false,
    this.suffixIcon,
    this.keyboardType  = TextInputType.text,
    this.validator,
    this.focusNode,
    this.onFieldSubmitted,
    this.enabled = true,
  });

  final TextEditingController      controller;
  final String                     hint;
  final String                     label;
  final IconData                   icon;
  final bool                       isDark;
  final bool                       obscureText;
  final Widget?                    suffixIcon;
  final TextInputType              keyboardType;
  final String? Function(String?)? validator;
  final FocusNode?                 focusNode;
  final void Function(String)?     onFieldSubmitted;
  final bool                       enabled;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller:       controller,
      obscureText:      obscureText,
      keyboardType:     keyboardType,
      focusNode:        focusNode,
      onFieldSubmitted: onFieldSubmitted,
      enabled:          enabled,
      style: AppTextStyles.dark.bodyMedium.copyWith(
        color: isDark
            ? AppColors.darkTextPrimary
            : AppColors.lightTextPrimary,
      ),
      decoration: InputDecoration(
        hintText:  hint,
        labelText: label,
        prefixIcon: Icon(
          icon,
          color: isDark
              ? AppColors.darkTextMuted
              : AppColors.lightTextMuted,
          size: AppSizes.iconSm,
        ),
        suffixIcon: suffixIcon,
      ),
      validator: validator,
    );
  }
}

// ─────────────────────────────────────────────
// 👤 CONTINUE AS GUEST BUTTON
// ─────────────────────────────────────────────
class GuestButton extends StatelessWidget {
  const GuestButton({
    super.key,
    required this.isDark,
    required this.onTap,
  });

  final bool         isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width:  double.infinity,
        height: AppSizes.buttonHeightMd,
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.button),
          border: Border.all(
            color: isDark
                ? AppColors.darkBorderAccent.withOpacity(0.5)
                : AppColors.lightBorderAccent.withOpacity(0.5),
            width: AppSizes.borderNormal,
          ),
        ),
        child: Center(
          child: Text(
            'Continue as Guest',
            style: AppTextStyles.dark.labelLarge.copyWith(
              color: isDark
                  ? AppColors.darkTextMuted
                  : AppColors.lightTextMuted,
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// 🔗 AUTH SWITCH LINK (Sign in ↔ Sign up)
// ─────────────────────────────────────────────
class AuthSwitchLink extends StatelessWidget {
  const AuthSwitchLink({
    super.key,
    required this.message,
    required this.actionLabel,
    required this.isDark,
    required this.onTap,
  });

  final String       message;
  final String       actionLabel;
  final bool         isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          '$message ',
          style: AppTextStyles.dark.bodySmall.copyWith(
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
          ),
        ),
        GestureDetector(
          onTap: onTap,
          child: Text(
            actionLabel,
            style: AppTextStyles.dark.bodySmall.copyWith(
              color: isDark
                  ? AppColors.primaryBlueLight
                  : AppColors.primaryBlue,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationColor: isDark
                  ? AppColors.primaryBlueLight
                  : AppColors.primaryBlue,
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
// 🔵 AUTH LOGO WIDGET
// ─────────────────────────────────────────────
class AuthLogo extends StatelessWidget {
  const AuthLogo({super.key, required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width:  72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [AppColors.primaryBlueBright, AppColors.primaryBlueDark],
              begin: Alignment.topLeft,
              end:   Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color:       AppColors.primaryBlue.withOpacity(0.4),
                blurRadius:  24,
                spreadRadius: 4,
              ),
            ],
          ),
          child: const Icon(
            Icons.checkroom_rounded,
            color: Colors.white,
            size:  36,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'StyleAI',
          style: AppTextStyles.dark.headlineMedium.copyWith(
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
            letterSpacing: 2.0,
          ),
        ),
      ],
    );
  }
}