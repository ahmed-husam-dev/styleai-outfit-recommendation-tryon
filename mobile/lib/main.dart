import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:styleai/firebase_options.dart';
import 'package:styleai/core/constants/app_constants.dart';
import 'package:styleai/core/routes/app_routes.dart';
import 'package:styleai/core/theme/app_theme.dart';
import 'package:styleai/providers/app_state_provider.dart';
import 'package:styleai/services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── Initialize Firebase ──
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // ── Initialize local notifications ──
  await NotificationService.initialize();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor:                    Colors.transparent,
      systemNavigationBarColor:          Colors.transparent,
      systemNavigationBarDividerColor:   Colors.transparent,
      statusBarIconBrightness:           Brightness.light,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  runApp(
    ChangeNotifierProvider(
      create: (_) => AppStateProvider(),
      child:  const StyleAIApp(),
    ),
  );
}

class StyleAIApp extends StatefulWidget {
  const StyleAIApp({super.key});

  @override
  State<StyleAIApp> createState() => _StyleAIAppState();

  static _StyleAIAppState of(BuildContext context) =>
      context.findAncestorStateOfType<_StyleAIAppState>()!;
}

class _StyleAIAppState extends State<StyleAIApp> {
  ThemeMode _themeMode = ThemeMode.system;

  static const _kThemeKey = 'theme_mode'; // 'light' | 'dark' | 'system'

  ThemeMode get themeMode => _themeMode;
  bool get isDark => _themeMode == ThemeMode.dark;

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final prefs  = await SharedPreferences.getInstance();
    final saved  = prefs.getString(_kThemeKey);
    final mode   = saved == 'dark'  ? ThemeMode.dark
                 : saved == 'light' ? ThemeMode.light
                 : ThemeMode.system;
    setState(() => _themeMode = mode);
  }

  Future<void> _saveTheme(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    final value = mode == ThemeMode.dark  ? 'dark'
                : mode == ThemeMode.light ? 'light'
                : 'system';
    await prefs.setString(_kThemeKey, value);
  }

  void toggleTheme() {
    final newMode =
        _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    setState(() => _themeMode = newMode);
    _saveTheme(newMode);
  }

  void setThemeMode(ThemeMode mode) {
    setState(() => _themeMode = mode);
    _saveTheme(mode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title:                      AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme:                      AppTheme.light,
      darkTheme:                  AppTheme.dark,
      themeMode:                  _themeMode,
      initialRoute:               AppRoutes.splash,
      routes:                     AppRoutes.routes,
      onGenerateRoute:            AppRoutes.onGenerateRoute,
      scrollBehavior:             _NoGlowScrollBehavior(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: MediaQuery.of(context).textScaler.clamp(
            minScaleFactor: 0.8,
            maxScaleFactor: 1.2,
          ),
        ),
        child: child!,
      ),
    );
  }
}

class _NoGlowScrollBehavior extends ScrollBehavior {
  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}