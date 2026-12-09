import 'package:flutter/material.dart';
import 'app_colors.dart';

/// StyleAI — App Text Styles
/// All typography used across the application for both Dark and Light themes.
/// Matched exactly to the Figma design.
/// 
/// Font: Inter (primary) — clean, modern, highly legible on mobile
/// Usage: import this file and use e.g. AppTextStyles.dark.headlineLarge

class AppTextStyles {
  AppTextStyles._(); // prevent instantiation

  // ─────────────────────────────────────────────
  // 📦 FONT FAMILY
  // ─────────────────────────────────────────────
  static const String _fontFamily = 'Inter';

  // ─────────────────────────────────────────────
  // 🌑 DARK THEME TEXT STYLES
  // ─────────────────────────────────────────────
  static const _DarkTextStyles dark = _DarkTextStyles();

  // ─────────────────────────────────────────────
  // ☀️ LIGHT THEME TEXT STYLES
  // ─────────────────────────────────────────────
  static const _LightTextStyles light = _LightTextStyles();

  // ─────────────────────────────────────────────
  // 🔧 THEME-AWARE HELPER
  // Returns the correct style set based on current theme
  // ─────────────────────────────────────────────
  static _DarkTextStyles of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? dark : light as _DarkTextStyles;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 🌑 DARK TEXT STYLES CLASS
// ─────────────────────────────────────────────────────────────────────────────
class _DarkTextStyles {
  const _DarkTextStyles();

  // ── Display ──
  TextStyle get displayLarge => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 48,
        fontWeight: FontWeight.w800,
        color: AppColors.darkTextPrimary,
        letterSpacing: -1.0,
        height: 1.1,
      );

  TextStyle get displayMedium => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 40,
        fontWeight: FontWeight.w700,
        color: AppColors.darkTextPrimary,
        letterSpacing: -0.5,
        height: 1.15,
      );

  TextStyle get displaySmall => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 32,
        fontWeight: FontWeight.w700,
        color: AppColors.darkTextPrimary,
        letterSpacing: -0.5,
        height: 1.2,
      );

  // ── Headline ──
  TextStyle get headlineLarge => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 28,
        fontWeight: FontWeight.w700,
        color: AppColors.darkTextPrimary,
        letterSpacing: -0.3,
        height: 1.25,
      );

  TextStyle get headlineMedium => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 24,
        fontWeight: FontWeight.w600,
        color: AppColors.darkTextPrimary,
        letterSpacing: -0.2,
        height: 1.3,
      );

  TextStyle get headlineSmall => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: AppColors.darkTextPrimary,
        letterSpacing: -0.1,
        height: 1.35,
      );

  // ── Title ──
  TextStyle get titleLarge => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: AppColors.darkTextPrimary,
        letterSpacing: 0,
        height: 1.4,
      );

  TextStyle get titleMedium => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: AppColors.darkTextPrimary,
        letterSpacing: 0,
        height: 1.4,
      );

  TextStyle get titleSmall => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.darkTextPrimary,
        letterSpacing: 0.1,
        height: 1.45,
      );

  // ── Body ──
  TextStyle get bodyLarge => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: AppColors.darkTextPrimary,
        letterSpacing: 0.1,
        height: 1.5,
      );

  TextStyle get bodyMedium => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: AppColors.darkTextPrimary,
        letterSpacing: 0.1,
        height: 1.5,
      );

  TextStyle get bodySmall => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: AppColors.darkTextSecondary,
        letterSpacing: 0.2,
        height: 1.5,
      );

  // ── Label ──
  TextStyle get labelLarge => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: AppColors.darkTextPrimary,
        letterSpacing: 0.5,
        height: 1.4,
      );

  TextStyle get labelMedium => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: AppColors.darkTextSecondary,
        letterSpacing: 0.5,
        height: 1.4,
      );

  TextStyle get labelSmall => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 10,
        fontWeight: FontWeight.w500,
        color: AppColors.darkTextMuted,
        letterSpacing: 1.0,
        height: 1.4,
      );

  // ── Special / App-specific ──

  // App name (StyleAI logo text)
  TextStyle get appName => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 42,
        fontWeight: FontWeight.w700,
        color: AppColors.darkTextPrimary,
        letterSpacing: 2.0,
        height: 1.1,
      );

  // Onboarding title
  TextStyle get onboardingTitle => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: AppColors.darkTextPrimary,
        letterSpacing: -0.2,
        height: 1.3,
      );

  // Onboarding subtitle
  TextStyle get onboardingSubtitle => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: AppColors.darkTextSecondary,
        letterSpacing: 0.1,
        height: 1.6,
      );

  // Weather temperature
  TextStyle get weatherTemp => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 48,
        fontWeight: FontWeight.w300,
        color: AppColors.darkTextPrimary,
        letterSpacing: -2.0,
        height: 1.0,
      );

  // Section header
  TextStyle get sectionHeader => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: AppColors.darkTextPrimary,
        letterSpacing: 0.5,
        height: 1.3,
      );

  // Event time
  TextStyle get eventTime => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: AppColors.darkTextMuted,
        letterSpacing: 0.3,
        height: 1.4,
      );

  // AI score
  TextStyle get aiScore => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppColors.darkTextPrimary,
        letterSpacing: 0.2,
        height: 1.3,
      );

  // Button text
  TextStyle get button => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: AppColors.darkTextPrimary,
        letterSpacing: 0.5,
        height: 1.2,
      );

  // Button text small
  TextStyle get buttonSmall => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.darkTextPrimary,
        letterSpacing: 0.3,
        height: 1.2,
      );

  // Caption / hint
  TextStyle get caption => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 11,
        fontWeight: FontWeight.w400,
        color: AppColors.darkTextMuted,
        letterSpacing: 0.3,
        height: 1.5,
      );

  // Badge / chip text
  TextStyle get badge => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 10,
        fontWeight: FontWeight.w700,
        color: AppColors.darkTextPrimary,
        letterSpacing: 1.2,
        height: 1.2,
      );

  // Price text
  TextStyle get price => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppColors.primaryBlueLight,
        letterSpacing: 0.2,
        height: 1.3,
      );

  // Nav bar label
  TextStyle get navLabel => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 10,
        fontWeight: FontWeight.w500,
        color: AppColors.darkNavBarInactive,
        letterSpacing: 0.3,
        height: 1.2,
      );

  // Input label
  TextStyle get inputLabel => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: AppColors.darkTextSecondary,
        letterSpacing: 0.2,
        height: 1.4,
      );

  // Link text
  TextStyle get link => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: AppColors.primaryBlueLight,
        letterSpacing: 0.1,
        height: 1.5,
        decoration: TextDecoration.underline,
        decorationColor: AppColors.primaryBlueLight,
      );

  // Tag / pill text
  TextStyle get tag => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: AppColors.primaryBlueLight,
        letterSpacing: 2.0,
        height: 1.2,
      );

  // Settings label
  TextStyle get settingsLabel => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: AppColors.darkTextPrimary,
        letterSpacing: 0.1,
        height: 1.4,
      );

  // Profile stat number
  TextStyle get profileStat => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: AppColors.darkTextPrimary,
        letterSpacing: -0.5,
        height: 1.2,
      );

  // Profile stat label
  TextStyle get profileStatLabel => const TextStyle(
        fontFamily: AppTextStyles._fontFamily,
        fontSize: 11,
        fontWeight: FontWeight.w400,
        color: AppColors.darkTextSecondary,
        letterSpacing: 0.3,
        height: 1.4,
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// ☀️ LIGHT TEXT STYLES CLASS
// Extends dark styles but overrides colors to light theme equivalents
// ─────────────────────────────────────────────────────────────────────────────
class _LightTextStyles extends _DarkTextStyles {
  const _LightTextStyles();

  @override
  TextStyle get displayLarge =>
      super.displayLarge.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get displayMedium =>
      super.displayMedium.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get displaySmall =>
      super.displaySmall.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get headlineLarge =>
      super.headlineLarge.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get headlineMedium =>
      super.headlineMedium.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get headlineSmall =>
      super.headlineSmall.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get titleLarge =>
      super.titleLarge.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get titleMedium =>
      super.titleMedium.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get titleSmall =>
      super.titleSmall.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get bodyLarge =>
      super.bodyLarge.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get bodyMedium =>
      super.bodyMedium.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get bodySmall =>
      super.bodySmall.copyWith(color: AppColors.lightTextSecondary);

  @override
  TextStyle get labelLarge =>
      super.labelLarge.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get labelMedium =>
      super.labelMedium.copyWith(color: AppColors.lightTextSecondary);

  @override
  TextStyle get labelSmall =>
      super.labelSmall.copyWith(color: AppColors.lightTextMuted);

  @override
  TextStyle get appName =>
      super.appName.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get onboardingTitle =>
      super.onboardingTitle.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get onboardingSubtitle =>
      super.onboardingSubtitle.copyWith(color: AppColors.lightTextSecondary);

  @override
  TextStyle get weatherTemp =>
      super.weatherTemp.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get sectionHeader =>
      super.sectionHeader.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get eventTime =>
      super.eventTime.copyWith(color: AppColors.lightTextMuted);

  @override
  TextStyle get button =>
      super.button.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get buttonSmall =>
      super.buttonSmall.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get caption =>
      super.caption.copyWith(color: AppColors.lightTextMuted);

  @override
  TextStyle get navLabel =>
      super.navLabel.copyWith(color: AppColors.lightNavBarInactive);

  @override
  TextStyle get inputLabel =>
      super.inputLabel.copyWith(color: AppColors.lightTextSecondary);

  @override
  TextStyle get settingsLabel =>
      super.settingsLabel.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get profileStat =>
      super.profileStat.copyWith(color: AppColors.lightTextPrimary);

  @override
  TextStyle get profileStatLabel =>
      super.profileStatLabel.copyWith(color: AppColors.lightTextSecondary);
}