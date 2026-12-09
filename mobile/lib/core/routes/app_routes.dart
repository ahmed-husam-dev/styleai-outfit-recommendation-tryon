import 'package:flutter/material.dart';
import 'package:styleai/features/auth/screens/splash_screen.dart';
import 'package:styleai/features/auth/screens/onboarding_screen.dart';
import 'package:styleai/features/auth/screens/login_screen.dart';
import 'package:styleai/features/auth/screens/register_screen.dart';
import 'package:styleai/features/profile/screens/complete_profile_screen.dart';
import 'package:styleai/features/home/screens/home_screen.dart';
import 'package:styleai/features/home/screens/calendar_screen.dart';
import 'package:styleai/features/home/screens/add_event_screen.dart';
import 'package:styleai/features/wardrobe/screens/wardrobe_screen.dart';
import 'package:styleai/features/wardrobe/screens/add_clothing_screen.dart';
import 'package:styleai/features/try_on/screens/try_on_screen.dart';
import 'package:styleai/features/recommendation/screens/discover_screen.dart';
import 'package:styleai/features/profile/screens/profile_screen.dart';
import 'package:styleai/features/profile/screens/saved_outfits_screen.dart';
import 'package:styleai/features/settings/screens/settings_screen.dart';
import 'package:styleai/shared/widgets/main_layout.dart';
import 'package:styleai/models/event_model.dart';
import 'package:styleai/models/wardrobe_item_model.dart';

/// StyleAI — App Routes
/// Defines all named routes and navigation logic.
///
/// Usage:
///   AppRoutes.push(context, AppRoutes.home)
///   AppRoutes.pushReplacement(context, AppRoutes.login)
///   AppRoutes.pushAndClearStack(context, AppRoutes.main)

class AppRoutes {
  AppRoutes._();

  // ─────────────────────────────────────────────
  // 🗺️ ROUTE NAMES
  // ─────────────────────────────────────────────

  // ── Auth flow ──
  static const String splash          = '/';
  static const String onboarding      = '/onboarding';
  static const String login           = '/login';
  static const String register        = '/register';

  // ── Profile setup ──
  static const String completeProfile = '/complete-profile';

  // ── Main shell (bottom nav) ──
  static const String main            = '/main';

  // ── Main tabs ──
  static const String home            = '/home';
  static const String calendar        = '/calendar';
  static const String wardrobe        = '/wardrobe';
  static const String tryOn           = '/try-on';
  static const String discover        = '/discover';
  static const String profile         = '/profile';

  // ── Calendar sub-screens ──
  static const String addEvent        = '/calendar/add-event';

  // ── Wardrobe sub-screens ──
  static const String addClothing     = '/wardrobe/add';

  // ── Profile sub-screens ──
  static const String savedOutfits    = '/profile/saved-outfits';
  static const String editProfile     = '/profile/edit';

  // ── Settings ──
  static const String settings        = '/settings';

  // ─────────────────────────────────────────────
  // 🗺️ ROUTE MAP
  // ─────────────────────────────────────────────
  static Map<String, WidgetBuilder> get routes {
    return {
      splash:          (_) => const SplashScreen(),
      onboarding:      (_) => const OnboardingScreen(),
      login:           (_) => const LoginScreen(),
      register:        (_) => const RegisterScreen(),
      completeProfile: (_) => const CompleteProfileScreen(),
      main:            (_) => const MainLayout(),
      home:            (_) => const HomeScreen(),
      calendar:        (_) => const CalendarScreen(),
      // addEvent & addClothing handled by onGenerateRoute (they accept arguments)
      wardrobe:        (_) => const WardrobeScreen(),
      tryOn:           (_) => const TryOnScreen(),
      discover:        (_) => const DiscoverScreen(),
      profile:         (_) => const ProfileScreen(),
      savedOutfits:    (_) => const SavedOutfitsScreen(),
      editProfile:     (_) => const CompleteProfileScreen(),
      settings:        (_) => const SettingsScreen(),
    };
  }

  // ─────────────────────────────────────────────
  // 🔀 ROUTE GENERATOR (for routes with arguments)
  // ─────────────────────────────────────────────
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {

      case splash:
        return _buildRoute(const SplashScreen(), settings);

      case onboarding:
        return _buildRoute(const OnboardingScreen(), settings);

      case login:
        return _buildRoute(const LoginScreen(), settings);

      case register:
        return _buildRoute(const RegisterScreen(), settings);

      case completeProfile:
        return _buildRoute(const CompleteProfileScreen(), settings);

      case main:
        return _buildRoute(const MainLayout(), settings);

      case home:
        return _buildRoute(const HomeScreen(), settings);

      case calendar:
        return _buildRoute(const CalendarScreen(), settings);

      case addEvent:
        final event = settings.arguments as EventModel?;
        return _buildRoute(AddEventScreen(event: event), settings);

      case wardrobe:
        return _buildRoute(const WardrobeScreen(), settings);

      case addClothing:
        final item = settings.arguments as WardrobeItemModel?;
        return _buildRoute(AddClothingScreen(item: item), settings);

      case tryOn:
        return _buildRoute(const TryOnScreen(), settings);

      case discover:
        return _buildRoute(const DiscoverScreen(), settings);

      case profile:
        return _buildRoute(const ProfileScreen(), settings);

      case savedOutfits:
        return _buildRoute(const SavedOutfitsScreen(), settings);

      case editProfile:
        return _buildRoute(const CompleteProfileScreen(), settings);

      case AppRoutes.settings:
        return _buildRoute(const SettingsScreen(), settings);

      default:
        return _buildRoute(const _RouteNotFoundScreen(), settings);
    }
  }

  // ─────────────────────────────────────────────
  // 🔧 NAVIGATION HELPERS
  // ─────────────────────────────────────────────

  /// Push a named route
  static Future<T?> push<T>(
      BuildContext context, String routeName,
      {Object? arguments}) {
    return Navigator.pushNamed<T>(
        context, routeName, arguments: arguments);
  }

  /// Replace current route
  static Future<T?> pushReplacement<T>(
      BuildContext context, String routeName,
      {Object? arguments}) {
    return Navigator.pushReplacementNamed<T, dynamic>(
        context, routeName, arguments: arguments);
  }

  /// Push and clear entire stack (used after login/logout)
  static Future<T?> pushAndClearStack<T>(
      BuildContext context, String routeName,
      {Object? arguments}) {
    return Navigator.pushNamedAndRemoveUntil<T>(
      context,
      routeName,
      (route) => false,
      arguments: arguments,
    );
  }

  /// Go back
  static void pop<T>(BuildContext context, [T? result]) {
    Navigator.pop<T>(context, result);
  }

  /// Go back if possible
  static void popIfPossible(BuildContext context) {
    if (Navigator.canPop(context)) Navigator.pop(context);
  }

  /// Pop until a specific route
  static void popUntil(BuildContext context, String routeName) {
    Navigator.popUntil(context, ModalRoute.withName(routeName));
  }

  // ─────────────────────────────────────────────
  // 🎨 PAGE TRANSITION BUILDER
  // Smooth fade + subtle slide-up on every navigation
  // ─────────────────────────────────────────────
  static PageRouteBuilder _buildRoute(
      Widget screen, RouteSettings settings) {
    return PageRouteBuilder(
      settings: settings,
      pageBuilder: (context, animation, secondaryAnimation) =>
          screen,
      transitionsBuilder:
          (context, animation, secondaryAnimation, child) {
        const begin = Offset(0.0, 0.04);
        const end   = Offset.zero;
        const curve = Curves.easeOutCubic;

        final tween = Tween(begin: begin, end: end)
            .chain(CurveTween(curve: curve));
        final fadeTween =
            Tween<double>(begin: 0.0, end: 1.0)
                .chain(CurveTween(curve: curve));

        return FadeTransition(
          opacity: animation.drive(fadeTween),
          child: SlideTransition(
            position: animation.drive(tween),
            child: child,
          ),
        );
      },
      transitionDuration:
          const Duration(milliseconds: 350),
      reverseTransitionDuration:
          const Duration(milliseconds: 300),
    );
  }
}

// ─────────────────────────────────────────────
// ❓ ROUTE NOT FOUND SCREEN
// ─────────────────────────────────────────────
class _RouteNotFoundScreen extends StatelessWidget {
  const _RouteNotFoundScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size:  64,
              color: Colors.red,
            ),
            const SizedBox(height: 16),
            Text(
              '404 — Page Not Found',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'The route you requested does not exist.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => AppRoutes.pushAndClearStack(
                  context, AppRoutes.splash),
              child: const Text('Go to Home'),
            ),
          ],
        ),
      ),
    );
  }
}