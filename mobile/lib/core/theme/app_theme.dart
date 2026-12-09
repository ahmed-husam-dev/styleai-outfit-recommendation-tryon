import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:styleai/core/constants/app_colors.dart';
import 'package:styleai/core/constants/app_text_styles.dart';
import 'package:styleai/core/constants/app_constants.dart';

/// StyleAI — App Theme
/// Defines both Dark and Light ThemeData for the application.
/// Uses AppColors, AppTextStyles, and AppConstants for consistency.
///
/// Usage in main.dart:
///   MaterialApp(
///     theme: AppTheme.light,
///     darkTheme: AppTheme.dark,
///     themeMode: ThemeMode.dark, // or .light or .system
///   )

class AppTheme {
  AppTheme._();

  // ─────────────────────────────────────────────
  // 🌑 DARK THEME
  // ─────────────────────────────────────────────
  static ThemeData get dark {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: 'Inter',

      // ── Color Scheme ──
      colorScheme: const ColorScheme.dark(
        primary:        AppColors.primaryBlue,
        onPrimary:      AppColors.darkTextPrimary,
        secondary:      AppColors.accentBlue,
        onSecondary:    AppColors.darkTextPrimary,
        surface:        AppColors.darkSurface,
        onSurface:      AppColors.darkTextPrimary,
        error:          AppColors.error,
        onError:        AppColors.darkTextPrimary,
        outline:        AppColors.darkBorder,
        outlineVariant: AppColors.darkBorderSubtle,
        surfaceContainerHighest: AppColors.darkSurfaceElevated,
        onSurfaceVariant: AppColors.darkTextSecondary,
      ),

      // ── Scaffold ──
      scaffoldBackgroundColor: AppColors.darkBackground,

      // ── AppBar ──
      appBarTheme: AppBarTheme(
        backgroundColor:    AppColors.darkBackground,
        foregroundColor:    AppColors.darkTextPrimary,
        elevation:          0,
        scrolledUnderElevation: 0,
        centerTitle:        true,
        titleTextStyle:     AppTextStyles.dark.titleLarge,
        iconTheme: const IconThemeData(
          color: AppColors.darkIconPrimary,
          size:  AppSizes.iconMd,
        ),
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor:           Colors.transparent,
          statusBarIconBrightness:  Brightness.light,
          statusBarBrightness:      Brightness.dark,
        ),
      ),

      // ── Bottom Navigation Bar ──
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor:      AppColors.darkNavBar,
        selectedItemColor:    AppColors.darkNavBarActive,
        unselectedItemColor:  AppColors.darkNavBarInactive,
        selectedLabelStyle:   AppTextStyles.dark.navLabel.copyWith(
          color: AppColors.darkNavBarActive,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: AppTextStyles.dark.navLabel,
        showSelectedLabels:   true,
        showUnselectedLabels: true,
        type:                 BottomNavigationBarType.fixed,
        elevation:            0,
      ),

      // ── Navigation Bar (Material 3) ──
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor:      AppColors.darkNavBar,
        indicatorColor:       AppColors.primaryBlue.withOpacity(0.2),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(
              color: AppColors.darkNavBarActive,
              size:  AppSizes.iconMd,
            );
          }
          return const IconThemeData(
            color: AppColors.darkNavBarInactive,
            size:  AppSizes.iconMd,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppTextStyles.dark.navLabel.copyWith(
              color: AppColors.darkNavBarActive,
              fontWeight: FontWeight.w600,
            );
          }
          return AppTextStyles.dark.navLabel;
        }),
        elevation: 0,
        height: AppSizes.navBarHeight,
      ),

      // ── Card ──
      cardTheme: CardThemeData(
        color:        AppColors.darkSurface,
        elevation:    AppConstants.cardElevation,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: const BorderSide(
            color: AppColors.darkBorder,
            width: AppSizes.borderNormal,
          ),
        ),
        margin: const EdgeInsets.all(0),
        clipBehavior: Clip.antiAlias,
      ),

      // ── Elevated Button ──
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor:    AppColors.darkButtonPrimary,
          foregroundColor:    AppColors.darkTextPrimary,
          disabledBackgroundColor: AppColors.darkButtonDisabled,
          disabledForegroundColor: AppColors.darkTextDisabled,
          elevation:          0,
          shadowColor:        Colors.transparent,
          minimumSize: const Size(double.infinity, AppSizes.buttonHeightMd),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
          textStyle: AppTextStyles.dark.button,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical:   AppSpacing.md,
          ),
        ),
      ),

      // ── Outlined Button ──
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primaryBlueLight,
          disabledForegroundColor: AppColors.darkTextDisabled,
          side: const BorderSide(
            color: AppColors.darkBorderAccent,
            width: AppSizes.borderNormal,
          ),
          minimumSize: const Size(double.infinity, AppSizes.buttonHeightMd),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
          textStyle: AppTextStyles.dark.button.copyWith(
            color: AppColors.primaryBlueLight,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical:   AppSpacing.md,
          ),
        ),
      ),

      // ── Text Button ──
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primaryBlueLight,
          textStyle: AppTextStyles.dark.button.copyWith(
            color: AppColors.primaryBlueLight,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
        ),
      ),

      // ── Input Decoration ──
      inputDecorationTheme: InputDecorationTheme(
        filled:      true,
        fillColor:   AppColors.darkInputBackground,
        hintStyle:   AppTextStyles.dark.bodyMedium.copyWith(
          color: AppColors.darkInputHint,
        ),
        labelStyle:  AppTextStyles.dark.inputLabel,
        errorStyle:  AppTextStyles.dark.caption.copyWith(
          color: AppColors.error,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical:   AppSpacing.md,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(
            color: AppColors.darkInputBorder,
            width: AppSizes.borderNormal,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(
            color: AppColors.darkInputBorder,
            width: AppSizes.borderNormal,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(
            color: AppColors.darkInputFocused,
            width: AppSizes.borderThick,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(
            color: AppColors.error,
            width: AppSizes.borderNormal,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(
            color: AppColors.error,
            width: AppSizes.borderThick,
          ),
        ),
      ),

      // ── Chip ──
      chipTheme: ChipThemeData(
        backgroundColor:        AppColors.darkChipInactive,
        selectedColor:          AppColors.darkChipActive,
        disabledColor:          AppColors.darkButtonDisabled,
        labelStyle:             AppTextStyles.dark.labelMedium,
        secondaryLabelStyle:    AppTextStyles.dark.labelMedium.copyWith(
          color: AppColors.darkTextPrimary,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical:   AppSpacing.xs,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.chip),
          side: const BorderSide(
            color: AppColors.darkChipBorder,
            width: AppSizes.borderNormal,
          ),
        ),
        elevation: 0,
        pressElevation: 0,
      ),

      // ── Divider ──
      dividerTheme: const DividerThemeData(
        color:     AppColors.darkDivider,
        thickness: AppSizes.divider,
        space:     AppSpacing.lg,
      ),

      // ── Icon ──
      iconTheme: const IconThemeData(
        color: AppColors.darkIconPrimary,
        size:  AppSizes.iconMd,
      ),

      // ── Switch ──
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.darkTextPrimary;
          }
          return AppColors.darkTextDisabled;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.primaryBlue;
          }
          return AppColors.darkBorder;
        }),
      ),

      // ── Slider ──
      sliderTheme: SliderThemeData(
        activeTrackColor:   AppColors.primaryBlue,
        inactiveTrackColor: AppColors.darkBorder,
        thumbColor:         AppColors.primaryBlue,
        overlayColor:       AppColors.primaryBlue.withOpacity(0.15),
        trackHeight:        AppSizes.progressBar,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
      ),

      // ── Dialog ──
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.darkSurfaceOverlay,
        elevation:       0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dialog),
          side: const BorderSide(
            color: AppColors.darkBorder,
            width: AppSizes.borderNormal,
          ),
        ),
        titleTextStyle:   AppTextStyles.dark.headlineSmall,
        contentTextStyle: AppTextStyles.dark.bodyMedium,
      ),

      // ── Bottom Sheet ──
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor:      AppColors.darkSurface,
        modalBackgroundColor: AppColors.darkSurface,
        elevation:            0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
        ),
        clipBehavior: Clip.antiAlias,
      ),

      // ── Snack Bar ──
      snackBarTheme: SnackBarThemeData(
        backgroundColor:  AppColors.darkSurfaceElevated,
        contentTextStyle: AppTextStyles.dark.bodyMedium,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        behavior:   SnackBarBehavior.floating,
        elevation:  0,
        actionTextColor: AppColors.primaryBlueLight,
      ),

      // ── Tab Bar ──
      tabBarTheme: TabBarThemeData(
        labelColor:         AppColors.primaryBlueLight,
        unselectedLabelColor: AppColors.darkTextMuted,
        labelStyle:         AppTextStyles.dark.labelLarge.copyWith(
          color: AppColors.primaryBlueLight,
        ),
        unselectedLabelStyle: AppTextStyles.dark.labelLarge.copyWith(
          color: AppColors.darkTextMuted,
        ),
        indicatorColor:     AppColors.primaryBlue,
        indicatorSize:      TabBarIndicatorSize.label,
        dividerColor:       Colors.transparent,
      ),

      // ── Progress Indicator ──
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color:            AppColors.primaryBlue,
        linearTrackColor: AppColors.darkBorder,
        circularTrackColor: Colors.transparent,
      ),

      // ── List Tile ──
      listTileTheme: ListTileThemeData(
        tileColor:       Colors.transparent,
        textColor:       AppColors.darkTextPrimary,
        iconColor:       AppColors.darkIconSecondary,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical:   AppSpacing.sm,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),

      // ── Text Selection ──
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor:         AppColors.primaryBlue,
        selectionColor:      AppColors.accentBlue,
        selectionHandleColor: AppColors.primaryBlue,
      ),

      // ── Page Transitions ──
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.iOS:     CupertinoPageTransitionsBuilder(),
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
    );
  }

  // ─────────────────────────────────────────────
  // ☀️ LIGHT THEME
  // ─────────────────────────────────────────────
  static ThemeData get light {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: 'Inter',

      // ── Color Scheme ──
      colorScheme: const ColorScheme.light(
        primary:        AppColors.primaryBlue,
        onPrimary:      AppColors.lightTextPrimary,
        secondary:      AppColors.accentBlue,
        onSecondary:    AppColors.lightTextPrimary,
        surface:        AppColors.lightSurface,
        onSurface:      AppColors.lightTextPrimary,
        error:          AppColors.error,
        onError:        Colors.white,
        outline:        AppColors.lightBorder,
        outlineVariant: AppColors.lightBorderSubtle,
        surfaceContainerHighest: AppColors.lightSurfaceElevated,
        onSurfaceVariant: AppColors.lightTextSecondary,
      ),

      // ── Scaffold ──
      scaffoldBackgroundColor: AppColors.lightBackground,

      // ── AppBar ──
      appBarTheme: AppBarTheme(
        backgroundColor:    AppColors.lightBackground,
        foregroundColor:    AppColors.lightTextPrimary,
        elevation:          0,
        scrolledUnderElevation: 0,
        centerTitle:        true,
        titleTextStyle:     AppTextStyles.light.titleLarge,
        iconTheme: const IconThemeData(
          color: AppColors.lightIconPrimary,
          size:  AppSizes.iconMd,
        ),
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor:           Colors.transparent,
          statusBarIconBrightness:  Brightness.dark,
          statusBarBrightness:      Brightness.light,
        ),
      ),

      // ── Bottom Navigation Bar ──
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor:      AppColors.lightNavBar,
        selectedItemColor:    AppColors.lightNavBarActive,
        unselectedItemColor:  AppColors.lightNavBarInactive,
        selectedLabelStyle:   AppTextStyles.light.navLabel.copyWith(
          color: AppColors.lightNavBarActive,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: AppTextStyles.light.navLabel,
        showSelectedLabels:   true,
        showUnselectedLabels: true,
        type:                 BottomNavigationBarType.fixed,
        elevation:            0,
      ),

      // ── Navigation Bar (Material 3) ──
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor:  AppColors.lightNavBar,
        indicatorColor:   AppColors.primaryBlue.withOpacity(0.15),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(
              color: AppColors.lightNavBarActive,
              size:  AppSizes.iconMd,
            );
          }
          return const IconThemeData(
            color: AppColors.lightNavBarInactive,
            size:  AppSizes.iconMd,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppTextStyles.light.navLabel.copyWith(
              color: AppColors.lightNavBarActive,
              fontWeight: FontWeight.w600,
            );
          }
          return AppTextStyles.light.navLabel;
        }),
        elevation: 0,
        height: AppSizes.navBarHeight,
      ),

      // ── Card ──
      cardTheme: CardThemeData(
        color:     AppColors.lightSurface,
        elevation: AppConstants.cardElevation,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: const BorderSide(
            color: AppColors.lightBorder,
            width: AppSizes.borderNormal,
          ),
        ),
        margin:       const EdgeInsets.all(0),
        clipBehavior: Clip.antiAlias,
      ),

      // ── Elevated Button ──
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor:    AppColors.lightButtonPrimary,
          foregroundColor:    Colors.white,
          disabledBackgroundColor: AppColors.lightButtonDisabled,
          disabledForegroundColor: AppColors.lightTextDisabled,
          elevation:          0,
          shadowColor:        Colors.transparent,
          minimumSize: const Size(double.infinity, AppSizes.buttonHeightMd),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
          textStyle: AppTextStyles.light.button.copyWith(color: Colors.white),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical:   AppSpacing.md,
          ),
        ),
      ),

      // ── Outlined Button ──
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primaryBlue,
          side: const BorderSide(
            color: AppColors.lightBorderAccent,
            width: AppSizes.borderNormal,
          ),
          minimumSize: const Size(double.infinity, AppSizes.buttonHeightMd),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
          textStyle: AppTextStyles.light.button.copyWith(
            color: AppColors.primaryBlue,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl,
            vertical:   AppSpacing.md,
          ),
        ),
      ),

      // ── Text Button ──
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primaryBlue,
          textStyle: AppTextStyles.light.button.copyWith(
            color: AppColors.primaryBlue,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
        ),
      ),

      // ── Input Decoration ──
      inputDecorationTheme: InputDecorationTheme(
        filled:    true,
        fillColor: AppColors.lightInputBackground,
        hintStyle: AppTextStyles.light.bodyMedium.copyWith(
          color: AppColors.lightInputHint,
        ),
        labelStyle:  AppTextStyles.light.inputLabel,
        errorStyle:  AppTextStyles.light.caption.copyWith(
          color: AppColors.error,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical:   AppSpacing.md,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(
            color: AppColors.lightInputBorder,
            width: AppSizes.borderNormal,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(
            color: AppColors.lightInputBorder,
            width: AppSizes.borderNormal,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(
            color: AppColors.lightInputFocused,
            width: AppSizes.borderThick,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(
            color: AppColors.error,
            width: AppSizes.borderNormal,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: const BorderSide(
            color: AppColors.error,
            width: AppSizes.borderThick,
          ),
        ),
      ),

      // ── Chip ──
      chipTheme: ChipThemeData(
        backgroundColor:     AppColors.lightChipInactive,
        selectedColor:       AppColors.lightChipActive,
        disabledColor:       AppColors.lightButtonDisabled,
        labelStyle:          AppTextStyles.light.labelMedium,
        secondaryLabelStyle: AppTextStyles.light.labelMedium.copyWith(
          color: Colors.white,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical:   AppSpacing.xs,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.chip),
          side: const BorderSide(
            color: AppColors.lightChipBorder,
            width: AppSizes.borderNormal,
          ),
        ),
        elevation:      0,
        pressElevation: 0,
      ),

      // ── Divider ──
      dividerTheme: const DividerThemeData(
        color:     AppColors.lightDivider,
        thickness: AppSizes.divider,
        space:     AppSpacing.lg,
      ),

      // ── Icon ──
      iconTheme: const IconThemeData(
        color: AppColors.lightIconPrimary,
        size:  AppSizes.iconMd,
      ),

      // ── Switch ──
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return AppColors.lightTextDisabled;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.primaryBlue;
          }
          return AppColors.lightBorder;
        }),
      ),

      // ── Slider ──
      sliderTheme: SliderThemeData(
        activeTrackColor:   AppColors.primaryBlue,
        inactiveTrackColor: AppColors.lightBorder,
        thumbColor:         AppColors.primaryBlue,
        overlayColor:       AppColors.primaryBlue.withOpacity(0.15),
        trackHeight:        AppSizes.progressBar,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
      ),

      // ── Dialog ──
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.lightSurface,
        elevation:       0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dialog),
          side: const BorderSide(
            color: AppColors.lightBorder,
            width: AppSizes.borderNormal,
          ),
        ),
        titleTextStyle:   AppTextStyles.light.headlineSmall,
        contentTextStyle: AppTextStyles.light.bodyMedium,
      ),

      // ── Bottom Sheet ──
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor:      AppColors.lightSurface,
        modalBackgroundColor: AppColors.lightSurface,
        elevation:            0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.sheet),
          ),
        ),
        clipBehavior: Clip.antiAlias,
      ),

      // ── Snack Bar ──
      snackBarTheme: SnackBarThemeData(
        backgroundColor:  AppColors.lightTextPrimary,
        contentTextStyle: AppTextStyles.light.bodyMedium.copyWith(
          color: AppColors.lightBackground,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        behavior:  SnackBarBehavior.floating,
        elevation: 0,
        actionTextColor: AppColors.primaryBlueLight,
      ),

      // ── Tab Bar ──
      tabBarTheme: TabBarThemeData(
        labelColor:           AppColors.primaryBlue,
        unselectedLabelColor: AppColors.lightTextMuted,
        labelStyle:           AppTextStyles.light.labelLarge.copyWith(
          color: AppColors.primaryBlue,
        ),
        unselectedLabelStyle: AppTextStyles.light.labelLarge.copyWith(
          color: AppColors.lightTextMuted,
        ),
        indicatorColor: AppColors.primaryBlue,
        indicatorSize:  TabBarIndicatorSize.label,
        dividerColor:   Colors.transparent,
      ),

      // ── Progress Indicator ──
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color:            AppColors.primaryBlue,
        linearTrackColor: AppColors.lightBorder,
        circularTrackColor: Colors.transparent,
      ),

      // ── List Tile ──
      listTileTheme: ListTileThemeData(
        tileColor:  Colors.transparent,
        textColor:  AppColors.lightTextPrimary,
        iconColor:  AppColors.lightIconSecondary,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical:   AppSpacing.sm,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),

      // ── Text Selection ──
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor:          AppColors.primaryBlue,
        selectionColor:       AppColors.accentBlue,
        selectionHandleColor: AppColors.primaryBlue,
      ),

      // ── Page Transitions ──
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.iOS:     CupertinoPageTransitionsBuilder(),
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
    );
  }

  // ─────────────────────────────────────────────
  // 🔧 HELPER — Get current theme brightness
  // ─────────────────────────────────────────────
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  /// Returns a value based on the current theme
  static T value<T>(BuildContext context, {required T dark, required T light}) =>
      isDark(context) ? dark : light;
}