import 'package:flutter/material.dart';

/// StyleAI — App Colors
/// All colors used across the application for both Dark and Light themes.
/// Matched exactly to the Figma design.

class AppColors {
  AppColors._(); // prevent instantiation

  // ─────────────────────────────────────────────
  // 🎨 BRAND / ACCENT COLORS (shared by both themes)
  // ─────────────────────────────────────────────
  static const Color primaryBlue        = Color(0xFF2D7DD2); // main blue accent
  static const Color primaryBlueDark    = Color(0xFF1565C0); // darker blue
  static const Color primaryBlueLight   = Color(0xFF64B5F6); // lighter blue
  static const Color primaryBlueBright  = Color(0xFF1E88E5); // bright blue (buttons)

  static const Color accentBlue         = Color(0xFF4A90D9); // secondary accent
  static const Color accentBlueSoft     = Color(0xFF90CAF9); // soft blue (subtitles)

  static const Color success            = Color(0xFF4CAF50); // green
  static const Color warning            = Color(0xFFFF9800); // orange
  static const Color error              = Color(0xFFE53935); // red
  static const Color highPriority       = Color(0xFFE53935); // red badge
  static const Color mediumPriority     = Color(0xFFFF9800); // orange badge

  static const Color aiScoreBadge       = Color(0xFF2D7DD2); // AI score badge bg
  static const Color starRating         = Color(0xFFFFD700); // gold star

  // ─────────────────────────────────────────────
  // 🌑 DARK THEME COLORS
  // ─────────────────────────────────────────────

  // Backgrounds
  static const Color darkBackground        = Color(0xFF0A1628); // main scaffold bg
  static const Color darkBackgroundMid     = Color(0xFF0D1F3C); // mid gradient
  static const Color darkBackgroundDeep    = Color(0xFF071020); // deepest bg
  static const Color darkSurface           = Color(0xFF0F2040); // card / surface
  static const Color darkSurfaceElevated   = Color(0xFF132847); // elevated card
  static const Color darkSurfaceOverlay    = Color(0xFF1A3A6B); // overlay / modal bg

  // Borders
  static const Color darkBorder            = Color(0xFF1E3A5F); // default border
  static const Color darkBorderAccent      = Color(0xFF2D7DD2); // accent border
  static const Color darkBorderSubtle      = Color(0xFF162D4A); // subtle border

  // Text
  static const Color darkTextPrimary       = Color(0xFFFFFFFF); // primary text
  static const Color darkTextSecondary     = Color(0xFF90CAF9); // secondary text
  static const Color darkTextMuted         = Color(0xFF4A90D9); // muted / hint text
  static const Color darkTextDisabled      = Color(0xFF3A5A7A); // disabled text

  // Icons
  static const Color darkIconPrimary       = Color(0xFFFFFFFF);
  static const Color darkIconSecondary     = Color(0xFF64B5F6);
  static const Color darkIconMuted         = Color(0xFF4A90D9);

  // Navigation Bar
  static const Color darkNavBar            = Color(0xFF0D1F3C);
  static const Color darkNavBarActive      = Color(0xFF2D7DD2);
  static const Color darkNavBarInactive    = Color(0xFF3A5A7A);

  // Input Fields
  static const Color darkInputBackground   = Color(0xFF0F2040);
  static const Color darkInputBorder       = Color(0xFF1E3A5F);
  static const Color darkInputFocused      = Color(0xFF2D7DD2);
  static const Color darkInputHint         = Color(0xFF3A5A7A);

  // Buttons
  static const Color darkButtonPrimary     = Color(0xFF2D7DD2);
  static const Color darkButtonSecondary   = Color(0xFF1A3A6B);
  static const Color darkButtonDisabled    = Color(0xFF1E3A5F);
  static const Color darkButtonDestructive = Color(0xFFE53935);

  // Category / Filter Chips
  static const Color darkChipActive        = Color(0xFF2D7DD2);
  static const Color darkChipInactive      = Color(0xFF0F2040);
  static const Color darkChipBorder        = Color(0xFF1E3A5F);

  // Dividers
  static const Color darkDivider           = Color(0xFF1E3A5F);

  // Shimmer / Skeleton
  static const Color darkShimmerBase       = Color(0xFF0F2040);
  static const Color darkShimmerHighlight  = Color(0xFF1A3A6B);

  // ─────────────────────────────────────────────
  // ☀️ LIGHT THEME COLORS
  // ─────────────────────────────────────────────

  // Backgrounds
  static const Color lightBackground       = Color(0xFFF5F8FF); // main scaffold bg
  static const Color lightBackgroundMid    = Color(0xFFEBF2FF); // mid bg
  static const Color lightBackgroundDeep   = Color(0xFFDCEAFF); // deeper bg
  static const Color lightSurface          = Color(0xFFFFFFFF); // card / surface
  static const Color lightSurfaceElevated  = Color(0xFFF0F6FF); // elevated card
  static const Color lightSurfaceOverlay   = Color(0xFFE3EEFF); // overlay / modal

  // Borders
  static const Color lightBorder           = Color(0xFFCBDCF5); // default border
  static const Color lightBorderAccent     = Color(0xFF2D7DD2); // accent border
  static const Color lightBorderSubtle     = Color(0xFFDEEAFF); // subtle border

  // Text
  static const Color lightTextPrimary      = Color(0xFF0A1628); // primary text
  static const Color lightTextSecondary    = Color(0xFF1565C0); // secondary text
  static const Color lightTextMuted        = Color(0xFF4A90D9); // muted / hint
  static const Color lightTextDisabled     = Color(0xFFABC4E0); // disabled text

  // Icons
  static const Color lightIconPrimary      = Color(0xFF0A1628);
  static const Color lightIconSecondary    = Color(0xFF1565C0);
  static const Color lightIconMuted        = Color(0xFF4A90D9);

  // Navigation Bar
  static const Color lightNavBar           = Color(0xFFFFFFFF);
  static const Color lightNavBarActive     = Color(0xFF2D7DD2);
  static const Color lightNavBarInactive   = Color(0xFFABC4E0);

  // Input Fields
  static const Color lightInputBackground  = Color(0xFFFFFFFF);
  static const Color lightInputBorder      = Color(0xFFCBDCF5);
  static const Color lightInputFocused     = Color(0xFF2D7DD2);
  static const Color lightInputHint        = Color(0xFFABC4E0);

  // Buttons
  static const Color lightButtonPrimary    = Color(0xFF2D7DD2);
  static const Color lightButtonSecondary  = Color(0xFFE3EEFF);
  static const Color lightButtonDisabled   = Color(0xFFCBDCF5);
  static const Color lightButtonDestructive= Color(0xFFE53935);

  // Category / Filter Chips
  static const Color lightChipActive       = Color(0xFF2D7DD2);
  static const Color lightChipInactive     = Color(0xFFFFFFFF);
  static const Color lightChipBorder       = Color(0xFFCBDCF5);

  // Dividers
  static const Color lightDivider          = Color(0xFFCBDCF5);

  // Shimmer / Skeleton
  static const Color lightShimmerBase      = Color(0xFFE8EFF8);
  static const Color lightShimmerHighlight = Color(0xFFF5F8FF);

  // ─────────────────────────────────────────────
  // 🌫️ GRADIENTS
  // ─────────────────────────────────────────────

  // Dark theme background gradient
  static const LinearGradient darkBackgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [darkBackground, darkBackgroundMid, darkBackgroundDeep],
    stops: [0.0, 0.5, 1.0],
  );

  // Light theme background gradient
  static const LinearGradient lightBackgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [lightBackground, lightBackgroundMid, lightBackgroundDeep],
    stops: [0.0, 0.5, 1.0],
  );

  // Primary blue button gradient
  static const LinearGradient primaryButtonGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryBlueBright, primaryBlueDark],
  );

  // Logo / icon gradient
  static const LinearGradient logoGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFFFFFF), accentBlueSoft],
  );

  // Card shimmer gradient (dark)
  static const LinearGradient darkCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [darkSurface, darkSurfaceElevated],
  );

  // Card shimmer gradient (light)
  static const LinearGradient lightCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [lightSurface, lightSurfaceElevated],
  );

  // AI Score badge gradient
  static const LinearGradient aiScoreGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryBlueBright, primaryBlueDark],
  );

  // ─────────────────────────────────────────────
  // 🔵 OPACITY HELPERS
  // ─────────────────────────────────────────────
  static Color primaryBlueWithOpacity(double opacity) =>
      primaryBlue.withOpacity(opacity);

  static Color darkSurfaceWithOpacity(double opacity) =>
      darkSurface.withOpacity(opacity);

  static Color lightSurfaceWithOpacity(double opacity) =>
      lightSurface.withOpacity(opacity);

  static Color whiteWithOpacity(double opacity) =>
      Colors.white.withOpacity(opacity);

  static Color blackWithOpacity(double opacity) =>
      Colors.black.withOpacity(opacity);
}