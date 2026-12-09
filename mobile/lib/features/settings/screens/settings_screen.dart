import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:styleai/core/constants/app_colors.dart';
import 'package:styleai/core/constants/app_constants.dart';
import 'package:styleai/core/constants/app_text_styles.dart';
import 'package:styleai/core/routes/app_routes.dart';
import 'package:styleai/core/theme/app_theme.dart';
import 'package:styleai/main.dart';
import 'package:styleai/providers/app_state_provider.dart';
import 'package:styleai/services/auth_service.dart';
import 'package:styleai/services/notification_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double>   _fadeAnim;
  late Animation<double>   _slideAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(vsync: this, duration: AppDurations.slow);
    _fadeAnim  = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _slideAnim = Tween<double>(begin: 24.0, end: 0.0).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic));
    _animController.forward();
    _syncPermissionsWithOS();
  }

  /// Reads actual OS permission status and syncs the in-app toggles to match.
  Future<void> _syncPermissionsWithOS() async {
    final appState = context.read<AppStateProvider>();

    // Notifications
    final notifGranted = await NotificationService.isPermissionGranted();
    await appState.setNotificationsEnabled(notifGranted);

    // Location
    final locPerm = await Geolocator.checkPermission();
    final locGranted = locPerm == LocationPermission.always ||
        locPerm == LocationPermission.whileInUse;
    await appState.setLocationEnabled(locGranted);

    // Camera
    final camStatus = await Permission.camera.status;
    await appState.setCameraEnabled(camStatus.isGranted);
  }

  @override
  void dispose() { _animController.dispose(); super.dispose(); }

  // ignore: unused_element
  void _toggleTheme() => StyleAIApp.of(context).toggleTheme();

  // ── Permission toggle handlers ───────────────────────────────────────────

  /// Toggle notifications ON/OFF.
  /// ON  → requests OS permission first; reverts if denied.
  /// OFF → cancels all pending reminders and persists the preference.
  Future<void> _toggleNotifications(bool enable) async {
    final appState = context.read<AppStateProvider>();
    if (enable) {
      final granted = await NotificationService.requestPermission();
      if (!granted) {
        if (mounted) _showGoToSettingsDialog('Notifications');
        return; // don't flip the toggle
      }
    } else {
      // Cancel every pending reminder immediately
      await NotificationService.cancelAll();
    }
    await appState.setNotificationsEnabled(enable);
  }

  /// Toggle location ON/OFF.
  /// ON  → requests OS permission; fetches fresh weather on success.
  /// OFF → clears cached weather and persists the preference.
  Future<void> _toggleLocation(bool enable) async {
    final appState = context.read<AppStateProvider>();
    if (enable) {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever) {
        if (mounted) _showGoToSettingsDialog('Location');
        return;
      }
      if (perm == LocationPermission.denied) return; // dialog dismissed
      await appState.setLocationEnabled(true);
      // Fetch fresh weather now that permission is granted
      unawaited(appState.fetchWeather());
    } else {
      await appState.setLocationEnabled(false);
    }
  }

  /// Toggle camera ON/OFF against the real OS permission.
  /// ON  → requests OS permission; opens app settings if permanently denied.
  /// OFF → opens app settings so the user can revoke it manually.
  Future<void> _toggleCamera(bool enable) async {
    final appState = context.read<AppStateProvider>();
    if (enable) {
      final status = await Permission.camera.request();
      if (status.isGranted) {
        await appState.setCameraEnabled(true);
      } else if (status.isPermanentlyDenied) {
        if (mounted) _showGoToSettingsDialog('Camera');
      }
      // If just denied (dialog dismissed) — leave toggle OFF
    } else {
      await appState.setCameraEnabled(false);
      if (mounted) _showGoToSettingsDialog('Camera');
    }
  }

  /// Shows a dialog explaining that the OS permission was denied and
  /// offering to open the device app-settings so the user can grant it.
  void _showGoToSettingsDialog(String permissionName) {
    final isDark = AppTheme.isDark(context);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        title: Text('$permissionName Denied',
            style: TextStyle(color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)),
        content: Text(
          '$permissionName access was denied. '
          'Please enable it in your device Settings to use this feature.',
          style: TextStyle(color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Geolocator.openAppSettings();
            },
            child: const Text('Open Settings',
                style: TextStyle(color: AppColors.primaryBlue)),
          ),
        ],
      ),
    );
  }

  void _handleLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              // ── Firebase sign out + clear local state ──
              await AuthService.signOut();
              if (context.mounted) {
                context.read<AppStateProvider>().logout();
                AppRoutes.pushAndClearStack(context, AppRoutes.login);
              }
            },
            child: const Text('Logout', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
  }

  void _showSheet(String title, String content, bool isDark) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        expand: false,
        builder: (_, scrollController) => Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.sheet)),
          ),
          child: Column(children: [
            // Drag handle + fixed header
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.xxl, AppSpacing.lg, AppSpacing.xxl, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Center(child: Container(width: 40, height: 4,
                    decoration: BoxDecoration(
                        color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                        borderRadius: BorderRadius.circular(AppRadius.full)))),
                const SizedBox(height: AppSpacing.xl),
                Text(title, style: AppTextStyles.dark.headlineSmall.copyWith(
                    color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)),
                const SizedBox(height: AppSpacing.md),
                Divider(color: isDark ? AppColors.darkDivider : AppColors.lightDivider, height: 1),
              ]),
            ),
            // Scrollable body
            Expanded(
              child: SingleChildScrollView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(AppSpacing.xxl, AppSpacing.lg, AppSpacing.xxl, 0),
                child: Text(
                  content,
                  style: AppTextStyles.dark.bodyMedium.copyWith(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                    height: 1.7,
                  ),
                ),
              ),
            ),
            // Fixed footer button
            Padding(
              padding: EdgeInsets.fromLTRB(AppSpacing.xxl, AppSpacing.lg, AppSpacing.xxl,
                  MediaQuery.of(context).padding.bottom + AppSpacing.lg),
              child: GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: double.infinity, height: AppSizes.buttonHeightMd,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [AppColors.primaryBlueBright, AppColors.primaryBlueDark]),
                    borderRadius: BorderRadius.circular(AppRadius.button),
                  ),
                  child: Center(child: Text(AppStrings.done,
                      style: AppTextStyles.dark.button.copyWith(color: Colors.white))),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  // ── Legal & About content ────────────────────────────────────────────────

  static const _privacyPolicyText = '''
StyleAI collects and uses your data solely to power its AI fashion features.

WHAT WE COLLECT

• Profile information (name, gender, height, weight, body shape, style preferences) — used to personalise outfit recommendations.
• Wardrobe photos you upload — stored securely in Firebase Storage under your account and never shared.
• Location data (optional) — used only to fetch local weather conditions for context-aware suggestions. Location is not stored on our servers.
• Camera access (optional) — used only when you choose to photograph clothing items directly in the app.
• Calendar events you create — stored in your personal Firestore account and never shared.

HOW WE USE YOUR DATA

• All AI analysis (clothing recognition, outfit scoring, virtual try-on) is performed on your data and the results returned only to you.
• We do not sell, rent, or share your personal data with any third parties.
• Anonymised, aggregated usage statistics may be collected to improve app performance and features.

DATA SECURITY

• All data is protected by Firebase Authentication and encrypted at rest in your personal Firestore and Storage buckets.
• Communication between the app and our servers uses HTTPS encryption.
• You may delete your account and all associated data at any time by contacting us.

YOUR RIGHTS

• You have the right to access, correct, or delete your personal data at any time.
• You can disable location and camera access in Settings → Permissions at any time without affecting core app functionality.

Contact us: husamalkady2003@gmail.com
''';

  static const _termsOfServiceText = '''
By downloading or using StyleAI you agree to the following terms. Please read them carefully.

1. ELIGIBILITY
You must be at least 13 years old to use StyleAI. By using the app you confirm that you meet this requirement.

2. YOUR ACCOUNT
You are responsible for maintaining the confidentiality of your account credentials and for all activity that occurs under your account. Notify us immediately if you suspect unauthorised use.

3. YOUR CONTENT
Photos, wardrobe items, and other content you upload remain your property. By uploading content you grant StyleAI a limited, non-exclusive licence to process it for AI analysis within the app. This licence ends when you delete the content or your account.

4. AI RECOMMENDATIONS
Outfit suggestions, compatibility scores, and style advice are generated by AI models and are provided for inspiration and convenience only. StyleAI does not guarantee that any recommendation is suitable for a specific occasion, dress code, or individual.

5. VIRTUAL TRY-ON
The 2D virtual try-on feature uses IDM-VTON technology via Replicate. Results are approximate visual previews and may not perfectly reflect how a garment looks in person.

6. ACCEPTABLE USE
You agree not to:
• Upload illegal, harmful, abusive, or inappropriate content.
• Attempt to reverse-engineer, scrape, or misuse the app or its APIs.
• Use StyleAI for any commercial purpose without prior written consent.

7. INTELLECTUAL PROPERTY
All app design, branding, and AI model interfaces are the property of StyleAI. You may not reproduce or distribute them without permission.

8. LIMITATION OF LIABILITY
StyleAI is provided "as is" without warranty of any kind, express or implied. To the fullest extent permitted by law, we are not liable for any indirect, incidental, or consequential damages arising from your use of the app.

9. CHANGES TO TERMS
We may update these terms from time to time. We will notify you of significant changes. Continued use of the app after changes are posted constitutes your acceptance of the updated terms.

10. GOVERNING LAW
These terms are governed by applicable law. Any disputes shall be resolved through good-faith negotiation before any legal proceedings are initiated.

Last updated: May 2025
''';

  static const _aboutText = '''
StyleAI is an AI-powered smart wardrobe and personal styling assistant designed to make getting dressed effortless and fun.

FEATURES

Smart Wardrobe
Digitise your clothing collection with automatic AI categorisation powered by Fashion-CLIP. Items are tagged with category, colour, style, and subcategory — no manual input required.

Outfit Recommendations
A hybrid AI engine combining CompatibilityNet and OutfitTransformer suggests complete outfits tailored to your upcoming events, local weather, body profile, and personal style preferences.

Virtual Try-On
Powered by IDM-VTON via Replicate, see how individual garments look on your photo before you commit to wearing them — all from your phone.

Event Planner
Add upcoming events to your calendar and receive AI-curated outfit suggestions for each one. Confirm your chosen outfit and get a reminder notification before the event starts.

Discover & Trends
Explore curated outfit inspirations, browse trending styles, and save your favourite looks directly to your wardrobe.

TECHNOLOGY STACK

• Mobile: Flutter (Dart)
• Backend: FastAPI + Python
• Database & Auth: Firebase (Firestore, Storage, Authentication)
• AI models: Fashion-CLIP, CompatibilityNet, OutfitTransformer, IDM-VTON
• Infrastructure: Replicate API, Google Cloud

DEVELOPER

StyleAI was designed and developed by Husam Al-Kady as a graduation project.

VERSION

StyleAI v${AppStrings.appVersion}
© 2025 Husam Al-Kady. All rights reserved.
Built with ❤️ as a graduation project.
''';

  @override
  Widget build(BuildContext context) {
    final isDark   = AppTheme.isDark(context);
    final appState     = context.watch<AppStateProvider>();
    final email        = appState.user?.email ?? '';
    final faceImageUrl = appState.user?.faceImageUrl ?? '';
    final unit     = appState.measurementUnit;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      body: AnimatedBuilder(
        animation: _animController,
        builder: (context, child) => Opacity(opacity: _fadeAnim.value,
            child: Transform.translate(offset: Offset(0, _slideAnim.value), child: child)),
        child: Column(children: [
          // AppBar
          Container(
            padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + AppSpacing.sm,
                left: AppSpacing.screenHorizontal, right: AppSpacing.screenHorizontal, bottom: AppSpacing.md),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkBackground : AppColors.lightBackground,
              border: Border(bottom: BorderSide(color: isDark ? AppColors.darkBorder : AppColors.lightBorder, width: AppSizes.borderNormal)),
            ),
            child: Row(children: [
              GestureDetector(
                onTap: () => AppRoutes.pop(context),
                child: Container(width: 36, height: 36,
                  decoration: BoxDecoration(color: isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurfaceElevated,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder)),
                  child: Icon(Icons.arrow_back_rounded, color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary, size: AppSizes.iconSm)),
              ),
              const SizedBox(width: AppSpacing.md),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(AppStrings.settings, style: AppTextStyles.dark.titleMedium.copyWith(color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)),
                Text(AppStrings.customizeExp, style: AppTextStyles.dark.caption.copyWith(color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted)),
              ]),
            ]),
          ),
          // Content
          Expanded(child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenHorizontal, vertical: AppSpacing.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // Account card
              if (email.isNotEmpty) ...[
                _card(isDark, [
                  Padding(padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Row(children: [
                      Container(width: 44, height: 44,
                          decoration: BoxDecoration(shape: BoxShape.circle,
                              gradient: const LinearGradient(colors: [AppColors.primaryBlueBright, AppColors.primaryBlueDark])),
                          child: faceImageUrl.isNotEmpty
                              ? ClipOval(child: Image.network(faceImageUrl, width: 44, height: 44, fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Icon(Icons.person_rounded, color: Colors.white, size: AppSizes.iconSm)))
                              : const Icon(Icons.person_rounded, color: Colors.white, size: AppSizes.iconSm)),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Account', style: AppTextStyles.dark.settingsLabel.copyWith(color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)),
                        Text(email, style: AppTextStyles.dark.caption.copyWith(color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted), overflow: TextOverflow.ellipsis),
                      ])),
                      GestureDetector(
                        onTap: _handleLogout,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                          decoration: BoxDecoration(color: AppColors.error.withOpacity(0.08), borderRadius: BorderRadius.circular(AppRadius.full), border: Border.all(color: AppColors.error.withOpacity(0.3))),
                          child: Text(AppStrings.logout, style: AppTextStyles.dark.labelSmall.copyWith(color: AppColors.error)),
                        ),
                      ),
                    ]),
                  ),
                ]),
                const SizedBox(height: AppSpacing.sectionGap),
              ],

              // Appearance
              _label(AppStrings.appearance, isDark),
              const SizedBox(height: AppSpacing.sm),
              _card(isDark, [
                _themeSelectorTile(isDark, StyleAIApp.of(context).themeMode),
              ]),

              const SizedBox(height: AppSpacing.sectionGap),

              // Permissions
              _label(AppStrings.permissions, isDark),
              const SizedBox(height: AppSpacing.sm),
              _card(isDark, [
                _toggleTile(Icons.notifications_rounded, const Color(0xFF9C27B0),
                    AppStrings.notifications, AppStrings.notificationsSubtitle,
                    appState.notificationsEnabled, isDark, _toggleNotifications),
                _div(isDark),
                _toggleTile(Icons.location_on_rounded, AppColors.error,
                    AppStrings.locationAccess, AppStrings.locationSubtitle,
                    appState.locationEnabled, isDark, _toggleLocation),
                _div(isDark),
                _toggleTile(Icons.camera_alt_rounded, AppColors.primaryBlue,
                    AppStrings.cameraAccess, AppStrings.cameraSubtitle,
                    appState.cameraEnabled, isDark, _toggleCamera),
              ]),

              const SizedBox(height: AppSpacing.sectionGap),

              // Preferences
              _label(AppStrings.preferences, isDark),
              const SizedBox(height: AppSpacing.sm),
              _card(isDark, [
                Padding(padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, AppSpacing.sm),
                  child: Row(children: [
                    Container(width: 40, height: 40, decoration: BoxDecoration(color: AppColors.success.withOpacity(0.12), borderRadius: BorderRadius.circular(AppRadius.sm)),
                        child: const Icon(Icons.straighten_rounded, color: AppColors.success, size: AppSizes.iconSm)),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(AppStrings.measurementUnits, style: AppTextStyles.dark.settingsLabel.copyWith(color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)),
                      Text(AppStrings.measurementSubtitle, style: AppTextStyles.dark.caption.copyWith(color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted)),
                    ])),
                  ]),
                ),
                Padding(padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
                  child: Row(children: [
                    Expanded(child: _unitOption(AppStrings.metric, AppStrings.metricLabel, unit == 'Metric', isDark, () => context.read<AppStateProvider>().setMeasurementUnit('Metric'))),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: _unitOption(AppStrings.imperial, AppStrings.imperialLabel, unit == 'Imperial', isDark, () => context.read<AppStateProvider>().setMeasurementUnit('Imperial'))),
                  ]),
                ),
              ]),

              const SizedBox(height: AppSpacing.sectionGap),

              // Legal
              _label(AppStrings.legal, isDark),
              const SizedBox(height: AppSpacing.sm),
              _card(isDark, [
                _arrowTile(Icons.privacy_tip_outlined, AppColors.primaryBlue, AppStrings.privacyPolicy, AppStrings.privacySubtitle, isDark,
                    () => _showSheet(AppStrings.privacyPolicy, _privacyPolicyText, isDark)),
                _div(isDark),
                _arrowTile(Icons.description_outlined, AppColors.accentBlue, AppStrings.termsOfService, AppStrings.termsSubtitle, isDark,
                    () => _showSheet(AppStrings.termsOfService, _termsOfServiceText, isDark)),
                _div(isDark),
                _arrowTile(Icons.info_outline_rounded, AppColors.darkTextMuted, AppStrings.aboutStyleAI, 'Version ${AppStrings.appVersion}', isDark,
                    () => _showSheet(AppStrings.aboutStyleAI, _aboutText, isDark)),
              ]),

              const SizedBox(height: AppSpacing.xxl),
              // Footer
              Center(child: Column(children: [
                Container(width: 40, height: 40,
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(colors: [AppColors.primaryBlueBright, AppColors.primaryBlueDark])),
                    child: const Icon(Icons.checkroom_rounded, color: Colors.white, size: AppSizes.iconSm)),
                const SizedBox(height: AppSpacing.sm),
                Text(AppStrings.appName, style: AppTextStyles.dark.titleSmall.copyWith(color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary, letterSpacing: 1.5)),
                const SizedBox(height: AppSpacing.xs),
                Text('Version ${AppStrings.appVersion}', style: AppTextStyles.dark.caption.copyWith(color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted)),
                const SizedBox(height: AppSpacing.xs),
                Text('Made with ❤️ for fashion lovers', style: AppTextStyles.dark.caption.copyWith(color: isDark ? AppColors.darkTextDisabled : AppColors.lightTextDisabled)),
              ])),
              const SizedBox(height: AppSpacing.huge),
            ]),
          )),
        ]),
      ),
    );
  }

  Widget _themeSelectorTile(bool isDark, ThemeMode current) {
    final options = [
      (ThemeMode.light,  Icons.light_mode_rounded,   'Light'),
      (ThemeMode.system, Icons.brightness_auto_rounded, 'System'),
      (ThemeMode.dark,   Icons.dark_mode_rounded,    'Dark'),
    ];
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 40, height: 40,
            decoration: BoxDecoration(
              color: AppColors.primaryBlue.withOpacity(0.12),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(Icons.brightness_auto_rounded,
                color: AppColors.primaryBlueLight, size: AppSizes.iconSm)),
          const SizedBox(width: AppSpacing.md),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Theme', style: AppTextStyles.dark.settingsLabel.copyWith(
                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)),
            Text(
              current == ThemeMode.dark  ? 'Dark theme active'
            : current == ThemeMode.light ? 'Light theme active'
            : 'Following system setting',
              style: AppTextStyles.dark.caption.copyWith(
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted)),
          ]),
        ]),
        const SizedBox(height: AppSpacing.md),
        Row(children: options.map((opt) {
          final (mode, icon, label) = opt;
          final selected = current == mode;
          return Expanded(child: GestureDetector(
            onTap: () => StyleAIApp.of(context).setThemeMode(mode),
            child: Container(
              margin: const EdgeInsets.only(right: AppSpacing.xs),
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.primaryBlue.withOpacity(0.15)
                    : (isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurfaceElevated),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(
                  color: selected ? AppColors.primaryBlue : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon,
                    size: AppSizes.iconSm,
                    color: selected
                        ? AppColors.primaryBlueLight
                        : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted)),
                const SizedBox(height: AppSpacing.xs),
                Text(label,
                    style: AppTextStyles.dark.caption.copyWith(
                      color: selected
                          ? AppColors.primaryBlueLight
                          : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
                      fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                    )),
              ]),
            ),
          ));
        }).toList()),
      ]),
    );
  }

  Widget _label(String t, bool d) => Text(t, style: AppTextStyles.dark.labelLarge.copyWith(color: d ? AppColors.darkTextMuted : AppColors.lightTextMuted, letterSpacing: 0.8));

  Widget _card(bool isDark, List<Widget> children) => Container(
    decoration: BoxDecoration(
      color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
      boxShadow: [BoxShadow(color: Colors.black.withOpacity(isDark ? 0.12 : 0.04), blurRadius: AppConstants.shadowBlurSm, offset: const Offset(0, 2))],
    ),
    child: Column(children: children),
  );

  Widget _div(bool isDark) => Divider(color: isDark ? AppColors.darkDivider : AppColors.lightDivider, height: 1, thickness: 1, indent: AppSpacing.lg + 40 + AppSpacing.md, endIndent: AppSpacing.lg);

  Widget _toggleTile(IconData icon, Color iconColor, String label, String subtitle, bool value, bool isDark, ValueChanged<bool> onChanged) =>
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      child: Row(children: [
        Container(width: 40, height: 40, decoration: BoxDecoration(color: iconColor.withOpacity(0.12), borderRadius: BorderRadius.circular(AppRadius.sm)),
            child: Icon(icon, color: iconColor, size: AppSizes.iconSm)),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: AppTextStyles.dark.settingsLabel.copyWith(color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)),
          const SizedBox(height: 2),
          Text(subtitle, style: AppTextStyles.dark.caption.copyWith(color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted)),
        ])),
        Switch(value: value, onChanged: onChanged, activeThumbColor: AppColors.primaryBlue),
      ]),
    );

  Widget _arrowTile(IconData icon, Color iconColor, String label, String subtitle, bool isDark, VoidCallback onTap) =>
    GestureDetector(
      onTap: onTap, behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        child: Row(children: [
          Container(width: 40, height: 40, decoration: BoxDecoration(color: iconColor.withOpacity(0.12), borderRadius: BorderRadius.circular(AppRadius.sm)),
              child: Icon(icon, color: iconColor, size: AppSizes.iconSm)),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: AppTextStyles.dark.settingsLabel.copyWith(color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)),
            const SizedBox(height: 2),
            Text(subtitle, style: AppTextStyles.dark.caption.copyWith(color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted)),
          ])),
          Icon(Icons.chevron_right_rounded, color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted, size: AppSizes.iconMd),
        ]),
      ),
    );

  Widget _unitOption(String label, String sub, bool isActive, bool isDark, VoidCallback onTap) =>
    GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppDurations.normal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        decoration: BoxDecoration(
          gradient: isActive ? const LinearGradient(colors: [AppColors.primaryBlueBright, AppColors.primaryBlueDark]) : null,
          color: isActive ? null : (isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurfaceElevated),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: isActive ? AppColors.primaryBlue : (isDark ? AppColors.darkBorder : AppColors.lightBorder), width: isActive ? AppSizes.borderThick : AppSizes.borderNormal),
          boxShadow: isActive ? [BoxShadow(color: AppColors.primaryBlue.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 4))] : null,
        ),
        child: Column(children: [
          Text(label, style: AppTextStyles.dark.labelLarge.copyWith(color: isActive ? Colors.white : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary), fontWeight: isActive ? FontWeight.w700 : FontWeight.w500)),
          const SizedBox(height: 2),
          Text(sub, style: AppTextStyles.dark.caption.copyWith(color: isActive ? Colors.white.withOpacity(0.8) : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted))),
        ]),
      ),
    );
}