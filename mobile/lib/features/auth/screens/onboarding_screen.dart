import 'package:flutter/material.dart';
import 'package:styleai/core/constants/app_colors.dart';
import 'package:styleai/core/constants/app_constants.dart';
import 'package:styleai/core/constants/app_text_styles.dart';
import 'package:styleai/core/routes/app_routes.dart';
import 'package:styleai/core/theme/app_theme.dart';

/// StyleAI — Onboarding Screen
/// 4-page onboarding flow matching the Figma design.
/// Pages:
///   1. Digitize Your Wardrobe
///   2. Try On Any Outfit with AI
///   3. Plan Outfits for All Your Daily Events
///   4. AI-Powered Multi-Event Outfit Planning

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  late AnimationController _contentController;
  late Animation<double> _fadeAnim;
  late Animation<double> _slideAnim;

  // ── Onboarding page data ──
  static const List<_OnboardingPage> _pages = [
    _OnboardingPage(
      icon:     Icons.checkroom_rounded,
      title:    AppStrings.onboarding1Title,
      subtitle: AppStrings.onboarding1Subtitle,
    ),
    _OnboardingPage(
      icon:     Icons.accessibility_new_rounded,
      title:    AppStrings.onboarding2Title,
      subtitle: AppStrings.onboarding2Subtitle,
    ),
    _OnboardingPage(
      icon:     Icons.calendar_month_rounded,
      title:    AppStrings.onboarding3Title,
      subtitle: AppStrings.onboarding3Subtitle,
    ),
    _OnboardingPage(
      icon:       Icons.checkroom_rounded,    // unused — customIcon overrides
      customIcon: _AiBrainIcon(),
      title:      AppStrings.onboarding4Title,
      subtitle:   AppStrings.onboarding4Subtitle,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _contentController = AnimationController(
      vsync: this,
      duration: AppDurations.medium,
    );
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _contentController, curve: Curves.easeOut),
    );
    _slideAnim = Tween<double>(begin: 30.0, end: 0.0).animate(
      CurvedAnimation(parent: _contentController, curve: Curves.easeOutCubic),
    );
    _contentController.forward();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  void _onPageChanged(int index) {
    setState(() => _currentPage = index);
    _contentController
      ..reset()
      ..forward();
  }

  void _goNext() {
    if (_currentPage < _pages.length - 1) {
      _pageController.nextPage(
        duration: AppDurations.medium,
        curve: Curves.easeInOutCubic,
      );
    } else {
      _navigateToLogin();
    }
  }

  void _goBack() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: AppDurations.medium,
        curve: Curves.easeInOutCubic,
      );
    }
  }

  void _navigateToLogin() {
    AppRoutes.pushReplacement(context, AppRoutes.login);
  }

  bool get _isLastPage => _currentPage == _pages.length - 1;
  bool get _isFirstPage => _currentPage == 0;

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
          child: Column(
            children: [
              // ── Skip button ──
              _buildTopBar(isDark),

              // ── Page content ──
              Expanded(
                child: PageView.builder(
                  controller:     _pageController,
                  onPageChanged:  _onPageChanged,
                  itemCount:      _pages.length,
                  itemBuilder:    (context, index) => _OnboardingPageView(
                    page:        _pages[index],
                    isDark:      isDark,
                    fadeAnim:    _fadeAnim,
                    slideAnim:   _slideAnim,
                    isActive:    index == _currentPage,
                  ),
                ),
              ),

              // ── Bottom controls ──
              _buildBottomControls(isDark),
            ],
          ),
        ),
      ),
    );
  }

  // ── Top bar with skip ──
  Widget _buildTopBar(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenHorizontal,
        vertical:   AppSpacing.lg,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // App name / logo
          Row(
            children: [
              Container(
                width:  32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [AppColors.primaryBlueBright, AppColors.primaryBlueDark],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryBlue.withOpacity(0.4),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.checkroom_rounded,
                  color:  Colors.white,
                  size:   16,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                AppStrings.appName,
                style: AppTextStyles.dark.titleMedium.copyWith(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
            ],
          ),

          // Skip button
          TextButton(
            onPressed: _navigateToLogin,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical:   AppSpacing.xs,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.full),
                side: BorderSide(
                  color: isDark
                      ? AppColors.darkBorder
                      : AppColors.lightBorder,
                  width: AppSizes.borderNormal,
                ),
              ),
            ),
            child: Text(
              AppStrings.skip,
              style: AppTextStyles.dark.labelMedium.copyWith(
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Bottom controls: dots + buttons ──
  Widget _buildBottomControls(bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        AppSpacing.lg,
        AppSpacing.screenHorizontal,
        AppSpacing.xxl,
      ),
      child: Column(
        children: [
          // ── Page indicator dots ──
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              _pages.length,
              (index) => _buildDot(index, isDark),
            ),
          ),

          const SizedBox(height: AppSpacing.xxl),

          // ── Navigation buttons ──
          Row(
            children: [
              // Back button (hidden on first page)
              if (!_isFirstPage) ...[
                Expanded(
                  child: _OutlinedNavButton(
                    label:   AppStrings.back,
                    onTap:   _goBack,
                    isDark:  isDark,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
              ],

              // Next / Get Started button
              Expanded(
                flex: _isFirstPage ? 1 : 1,
                child: _PrimaryNavButton(
                  label:  _isLastPage
                      ? AppStrings.getStarted
                      : AppStrings.next,
                  onTap:  _goNext,
                  isDark: isDark,
                  isLast: _isLastPage,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Single indicator dot ──
  Widget _buildDot(int index, bool isDark) {
    final isActive = index == _currentPage;
    return AnimatedContainer(
      duration: AppDurations.normal,
      curve:    Curves.easeInOut,
      margin:   const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      width:    isActive ? 24.0 : 8.0,
      height:   8.0,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.full),
        color: isActive
            ? AppColors.primaryBlue
            : (isDark
                ? AppColors.darkBorder
                : AppColors.lightBorder),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// 📄 SINGLE ONBOARDING PAGE VIEW
// ─────────────────────────────────────────────
class _OnboardingPageView extends StatelessWidget {
  const _OnboardingPageView({
    required this.page,
    required this.isDark,
    required this.fadeAnim,
    required this.slideAnim,
    required this.isActive,
  });

  final _OnboardingPage  page;
  final bool             isDark;
  final Animation<double> fadeAnim;
  final Animation<double> slideAnim;
  final bool             isActive;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenHorizontal,
      ),
      child: AnimatedBuilder(
        animation: fadeAnim,
        builder: (context, child) => Opacity(
          opacity: isActive ? fadeAnim.value : 1.0,
          child: Transform.translate(
            offset: Offset(0, isActive ? slideAnim.value : 0),
            child: child,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // ── Illustration / Icon ──
            _buildIllustration(),

            const SizedBox(height: AppSpacing.xxxl),

            // ── Title ──
            Text(
              page.title,
              textAlign: TextAlign.center,
              style: AppTextStyles.dark.onboardingTitle.copyWith(
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),

            const SizedBox(height: AppSpacing.lg),

            // ── Subtitle ──
            Text(
              page.subtitle,
              textAlign: TextAlign.center,
              style: AppTextStyles.dark.onboardingSubtitle.copyWith(
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIllustration() {
    return Container(
      width:  AppSizes.onboardingIcon * 1.8,
      height: AppSizes.onboardingIcon * 1.8,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end:   Alignment.bottomRight,
          colors: isDark
              ? [AppColors.darkSurfaceElevated, AppColors.darkSurface]
              : [AppColors.lightSurfaceElevated, AppColors.lightSurface],
        ),
        border: Border.all(
          color: AppColors.primaryBlue.withOpacity(0.3),
          width: AppSizes.borderThick,
        ),
        boxShadow: [
          BoxShadow(
            color:       AppColors.primaryBlue.withOpacity(0.2),
            blurRadius:  40,
            spreadRadius: 8,
          ),
          BoxShadow(
            color: isDark
                ? Colors.black.withOpacity(0.3)
                : Colors.black.withOpacity(0.08),
            blurRadius:  20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Center(
        child: page.customIcon ?? ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            colors: [AppColors.primaryBlueLight, AppColors.primaryBlueDark],
            begin:  Alignment.topLeft,
            end:    Alignment.bottomRight,
          ).createShader(bounds),
          child: Icon(
            page.icon,
            size:  AppSizes.onboardingIcon * 0.65,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// 🔵 PRIMARY NAV BUTTON (Next / Get Started)
// ─────────────────────────────────────────────
class _PrimaryNavButton extends StatelessWidget {
  const _PrimaryNavButton({
    required this.label,
    required this.onTap,
    required this.isDark,
    required this.isLast,
  });

  final String       label;
  final VoidCallback onTap;
  final bool         isDark;
  final bool         isLast;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppDurations.normal,
        height:   AppSizes.buttonHeightMd,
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
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: AppTextStyles.dark.button.copyWith(
                color: Colors.white,
              ),
            ),
            if (!isLast) ...[
              const SizedBox(width: AppSpacing.sm),
              const Icon(
                Icons.arrow_forward_rounded,
                color: Colors.white,
                size:  AppSizes.iconSm,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// ⬜ OUTLINED NAV BUTTON (Back)
// ─────────────────────────────────────────────
class _OutlinedNavButton extends StatelessWidget {
  const _OutlinedNavButton({
    required this.label,
    required this.onTap,
    required this.isDark,
  });

  final String       label;
  final VoidCallback onTap;
  final bool         isDark;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: AppSizes.buttonHeightMd,
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkButtonSecondary
              : AppColors.lightButtonSecondary,
          borderRadius: BorderRadius.circular(AppRadius.button),
          border: Border.all(
            color: isDark
                ? AppColors.darkBorderAccent
                : AppColors.lightBorderAccent,
            width: AppSizes.borderNormal,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.arrow_back_rounded,
              color: isDark
                  ? AppColors.primaryBlueLight
                  : AppColors.primaryBlue,
              size: AppSizes.iconSm,
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              label,
              style: AppTextStyles.dark.button.copyWith(
                color: isDark
                    ? AppColors.primaryBlueLight
                    : AppColors.primaryBlue,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// 📦 ONBOARDING PAGE DATA MODEL
// ─────────────────────────────────────────────
class _OnboardingPage {
  const _OnboardingPage({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.customIcon,
  });

  final IconData    icon;
  final String      title;
  final String      subtitle;
  /// When set, replaces the default Icon widget inside the illustration circle.
  final Widget?     customIcon;
}

// ─────────────────────────────────────────────
// 🤖 AI TEXT ICON  (page 4)
// ─────────────────────────────────────────────
class _AiBrainIcon extends StatelessWidget {
  const _AiBrainIcon();

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (bounds) => const LinearGradient(
        colors: [AppColors.primaryBlueLight, AppColors.primaryBlueDark],
        begin:  Alignment.topLeft,
        end:    Alignment.bottomRight,
      ).createShader(bounds),
      child: const Text(
        'AI',
        style: TextStyle(
          color:       Colors.white,
          fontSize:    52,
          fontWeight:  FontWeight.w900,
          letterSpacing: 4,
        ),
      ),
    );
  }
}