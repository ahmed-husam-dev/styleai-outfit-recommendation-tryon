import 'dart:async' show unawaited;
import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:styleai/core/constants/app_colors.dart';
import 'package:styleai/core/constants/app_constants.dart';
import 'package:styleai/core/constants/app_text_styles.dart';
import 'package:styleai/core/routes/app_routes.dart';
import 'package:styleai/core/theme/app_theme.dart';
import 'package:styleai/models/user_model.dart';
import 'package:styleai/providers/app_state_provider.dart';
import 'package:styleai/services/firestore_service.dart';
import 'package:styleai/services/notification_service.dart';

/// StyleAI — Splash Screen
/// Displays the animated StyleAI logo with orbiting particles and glow effects.
/// Automatically navigates to OnboardingScreen after [AppDurations.splashNavigate].

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {

  // ── Animation controllers ──
  late AnimationController _glowController;
  late AnimationController _fadeController;
  late AnimationController _scaleController;
  late AnimationController _textController;
  late AnimationController _orbitController;

  // ── Animations ──
  late Animation<double> _glowAnim;
  late Animation<double> _fadeAnim;
  late Animation<double> _scaleAnim;
  late Animation<double> _textFadeAnim;
  late Animation<double> _textSlideAnim;
  late Animation<double> _orbitAnim;

  @override
  void initState() {
    super.initState();
    _initAnimations();
    _startSequence();
  }

  void _initAnimations() {
    // Glow pulse — repeating
    _glowController = AnimationController(
      vsync:    this,
      duration: AppDurations.glowPulse,
    )..repeat(reverse: true);

    _glowAnim = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _glowController, curve: Curves.easeInOut),
    );

    // Logo fade in
    _fadeController = AnimationController(
      vsync:    this,
      duration: AppDurations.verySlow,
    );
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeOut),
    );

    // Logo scale in (elastic)
    _scaleController = AnimationController(
      vsync:    this,
      duration: AppDurations.verySlow,
    );
    _scaleAnim = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.elasticOut),
    );

    // Text slide + fade
    _textController = AnimationController(
      vsync:    this,
      duration: AppDurations.slow,
    );
    _textFadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _textController, curve: Curves.easeOut),
    );
    _textSlideAnim = Tween<double>(begin: 30.0, end: 0.0).animate(
      CurvedAnimation(parent: _textController, curve: Curves.easeOut),
    );

    // Orbit — repeating
    _orbitController = AnimationController(
      vsync:    this,
      duration: AppDurations.orbit,
    )..repeat();
    _orbitAnim = Tween<double>(begin: 0, end: 2 * math.pi).animate(
      CurvedAnimation(parent: _orbitController, curve: Curves.linear),
    );
  }

  void _startSequence() {
    // Logo appears after short delay
    Future.delayed(AppDurations.splashLogo, () {
      if (mounted) {
        _fadeController.forward();
        _scaleController.forward();
      }
    });

    // Text appears after logo
    Future.delayed(AppDurations.splashText, () {
      if (mounted) _textController.forward();
    });

    // Navigate after full splash duration
    Future.delayed(AppDurations.splashNavigate, () {
      if (mounted) _navigate();
    });
  }

  Future<void> _navigate() async {
    try {
      final firebaseUser = FirebaseAuth.instance.currentUser;

      if (firebaseUser != null) {
        // ── User already logged in — restore session ──
        final profile =
            await FirestoreService.getUserProfile(firebaseUser.uid);
        if (!mounted) return;

        // Always use the Firebase Auth uid/email — the Firestore doc may
        // have been written by the backend (photo upload) without those fields.
        final userModel = UserModel.fromMap({
          ...?profile,
          'uid':   firebaseUser.uid,
          'email': firebaseUser.email ?? profile?['email'] ?? '',
        });

        final appState = context.read<AppStateProvider>();
        appState.setUser(userModel);
        await appState.loadFromFirestore(firebaseUser.uid);
        if (!mounted) return;
        unawaited(NotificationService.requestPermission());

        AppRoutes.pushAndClearStack(
          context,
          userModel.isProfileComplete
              ? AppRoutes.main
              : AppRoutes.completeProfile,
        );
      } else {
        // ── No session — show onboarding ──
        AppRoutes.pushAndClearStack(context, AppRoutes.onboarding);
      }
    } catch (_) {
      // Firebase not configured yet or network error — fall back to onboarding
      if (mounted) AppRoutes.pushAndClearStack(context, AppRoutes.onboarding);
    }
  }

  @override
  void dispose() {
    _glowController.dispose();
    _fadeController.dispose();
    _scaleController.dispose();
    _textController.dispose();
    _orbitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);

    return Scaffold(
      body: Container(
        width:  double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: isDark
              ? AppColors.darkBackgroundGradient
              : AppColors.lightBackgroundGradient,
        ),
        child: Stack(
          children: [
            // ── Background radial glow ──
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _glowAnim,
                builder: (context, _) => CustomPaint(
                  painter: _BackgroundGlowPainter(
                    opacity: _glowAnim.value,
                    isDark:  isDark,
                  ),
                ),
              ),
            ),

            // ── Orbiting particles ──
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _orbitAnim,
                builder: (context, _) => CustomPaint(
                  painter: _OrbitPainter(
                    angle:  _orbitAnim.value,
                    isDark: isDark,
                  ),
                ),
              ),
            ),

            // ── Center content ──
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Logo icon
                  AnimatedBuilder(
                    animation: Listenable.merge(
                        [_fadeAnim, _scaleAnim, _glowAnim]),
                    builder: (context, _) => Opacity(
                      opacity: _fadeAnim.value,
                      child: Transform.scale(
                        scale: _scaleAnim.value,
                        child: _buildLogoIcon(isDark),
                      ),
                    ),
                  ),

                  const SizedBox(height: AppSpacing.xxl),

                  // App name + badge
                  AnimatedBuilder(
                    animation: _textController,
                    builder: (context, _) => Opacity(
                      opacity: _textFadeAnim.value,
                      child: Transform.translate(
                        offset: Offset(0, _textSlideAnim.value),
                        child: _buildTextSection(isDark),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── Bottom tagline ──
            AnimatedBuilder(
              animation: _textController,
              builder: (context, _) => Positioned(
                bottom: 60,
                left:   0,
                right:  0,
                child: Opacity(
                  opacity: _textFadeAnim.value,
                  child: Text(
                    AppStrings.appTagline,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.dark.caption.copyWith(
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Logo Icon ──
  Widget _buildLogoIcon(bool isDark) {
    return AnimatedBuilder(
      animation: _glowAnim,
      builder: (context, _) {
        return Container(
          width:  AppSizes.logoContainer,
          height: AppSizes.logoContainer,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: isDark
                  ? [AppColors.darkSurfaceElevated, AppColors.darkSurface]
                  : [AppColors.lightSurfaceElevated, AppColors.lightSurface],
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.primaryBlue
                    .withOpacity(0.4 * _glowAnim.value),
                blurRadius:  40,
                spreadRadius: 10,
              ),
              BoxShadow(
                color: AppColors.primaryBlueDark
                    .withOpacity(0.3 * _glowAnim.value),
                blurRadius:  80,
                spreadRadius: 20,
              ),
            ],
            border: Border.all(
              color: AppColors.primaryBlue.withOpacity(0.6),
              width: AppSizes.borderThick,
            ),
          ),
          child: Center(
            child: ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                colors: [
                  AppColors.primaryBlueLight,
                  AppColors.primaryBlueDark,
                ],
                begin: Alignment.topLeft,
                end:   Alignment.bottomRight,
              ).createShader(bounds),
              child: Icon(
                Icons.checkroom_rounded,
                size:  AppSizes.logoIcon,
                color: Colors.white,
              ),
            ),
          ),
        );
      },
    );
  }

  // ── App Name + Badge ──
  Widget _buildTextSection(bool isDark) {
    return Column(
      children: [
        // App name with gradient shader
        ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            colors: isDark
                ? [Colors.white, AppColors.accentBlueSoft]
                : [AppColors.lightTextPrimary, AppColors.primaryBlue],
            begin: Alignment.topLeft,
            end:   Alignment.bottomRight,
          ).createShader(bounds),
          child: Text(
            AppStrings.appName,
            style: AppTextStyles.dark.appName,
          ),
        ),

        const SizedBox(height: AppSpacing.md),

        // AI • Fashion • Style pill badge
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical:   AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.full),
            border: Border.all(
              color: AppColors.primaryBlue.withOpacity(0.4),
              width: AppSizes.borderNormal,
            ),
            color: isDark
                ? AppColors.darkSurfaceOverlay.withOpacity(0.3)
                : AppColors.lightSurfaceOverlay.withOpacity(0.5),
          ),
          child: Text(
            AppStrings.appSubtitle,
            style: AppTextStyles.dark.tag.copyWith(
              color: isDark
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
// 🎨 BACKGROUND GLOW PAINTER
// ─────────────────────────────────────────────
class _BackgroundGlowPainter extends CustomPainter {
  const _BackgroundGlowPainter({
    required this.opacity,
    required this.isDark,
  });

  final double opacity;
  final bool   isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          AppColors.primaryBlueDark.withOpacity(0.25 * opacity),
          Colors.transparent,
        ],
        radius: 0.6,
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      size.width * 0.65,
      paint,
    );
  }

  @override
  bool shouldRepaint(_BackgroundGlowPainter old) =>
      old.opacity != opacity || old.isDark != isDark;
}

// ─────────────────────────────────────────────
// 🔵 ORBIT PAINTER
// ─────────────────────────────────────────────
class _OrbitPainter extends CustomPainter {
  const _OrbitPainter({
    required this.angle,
    required this.isDark,
  });

  final double angle;
  final bool   isDark;

  static const List<Map<String, double>> _orbits = [
    {'radius': 90,  'dotSize': 3.5, 'speed': 1.0,  'opacity': 0.7},
    {'radius': 115, 'dotSize': 2.5, 'speed': -0.7, 'opacity': 0.5},
    {'radius': 140, 'dotSize': 2.0, 'speed': 0.5,  'opacity': 0.35},
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width  / 2;
    final cy = size.height / 2;

    for (final orbit in _orbits) {
      final r     = orbit['radius']!;
      final s     = orbit['dotSize']!;
      final speed = orbit['speed']!;
      final op    = orbit['opacity']!;
      final a     = angle * speed;

      // Orbit ring
      final ringPaint = Paint()
        ..color       = AppColors.primaryBlue.withOpacity(op * 0.2)
        ..style       = PaintingStyle.stroke
        ..strokeWidth = 0.5;
      canvas.drawCircle(Offset(cx, cy), r, ringPaint);

      // Dot position
      final dx = cx + r * math.cos(a);
      final dy = cy + r * math.sin(a);

      // Glow behind dot
      final glowPaint = Paint()
        ..color      = AppColors.primaryBlue.withOpacity(op * 0.3)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawCircle(Offset(dx, dy), s * 2, glowPaint);

      // Dot
      final dotPaint = Paint()
        ..color = AppColors.primaryBlueLight.withOpacity(op)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(dx, dy), s, dotPaint);
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter old) =>
      old.angle != angle || old.isDark != isDark;
}