import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:styleai/core/constants/app_colors.dart';
import 'package:styleai/core/constants/app_constants.dart';
import 'package:styleai/core/constants/app_text_styles.dart';
import 'package:styleai/core/routes/app_routes.dart';
import 'package:styleai/core/theme/app_theme.dart';
import 'package:styleai/providers/app_state_provider.dart';
import 'package:styleai/services/auth_service.dart';

/// StyleAI — Profile Screen
/// Reads real user data from AppStateProvider.

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double>   _fadeAnim;
  late Animation<double>   _slideAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
        vsync: this, duration: AppDurations.slow);
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _slideAnim = Tween<double>(begin: 24.0, end: 0.0).animate(
        CurvedAnimation(
            parent: _animController, curve: Curves.easeOutCubic));
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _handleLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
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
            child: const Text('Logout',
                style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark   = AppTheme.isDark(context);
    // ── Read real user data ──
    final appState = context.watch<AppStateProvider>();
    final user     = appState.user;

    // Real values
    final name           = user?.name.isNotEmpty == true ? user!.name : 'My Profile';
    final gender         = user?.gender ?? '';
    final height         = user?.height ?? 0.0;
    final weight         = user?.weight ?? 0.0;
    final displayH       = appState.displayHeight(height);
    final displayW       = appState.displayWeight(weight);
    final styles         = user?.stylePreferences ?? [];
    final wardrobeCount  = appState.wardrobeCount;
    final savedCount     = appState.savedOutfitsCount;
    final eventsCount    = appState.upcomingEvents.length;
    final faceImageUrl   = user?.faceImageUrl ?? '';

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      body: AnimatedBuilder(
        animation: _animController,
        builder: (context, child) => Opacity(
          opacity: _fadeAnim.value,
          child: Transform.translate(
              offset: Offset(0, _slideAnim.value), child: child),
        ),
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // ── Header with REAL user data ──
            SliverToBoxAdapter(
              child: _buildHeader(
                  isDark, name, gender, height, weight, displayH, displayW, faceImageUrl),
            ),

            // ── Stats with REAL counts ──
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenHorizontal),
                child: _buildStats(
                    isDark, wardrobeCount, savedCount, eventsCount),
              ),
            ),

            const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.sectionGap)),

            // ── Style preferences with REAL data ──
            if (styles.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.screenHorizontal),
                  child: _buildStylePreferences(isDark, styles),
                ),
              ),

            if (styles.isNotEmpty)
              const SliverToBoxAdapter(
                  child: SizedBox(height: AppSpacing.sectionGap)),

            // ── Quick actions ──
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenHorizontal),
                child: _buildQuickActions(isDark, savedCount),
              ),
            ),

            const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.huge)),
          ],
        ),
      ),
    );
  }

  // ── Header ──
  Widget _buildHeader(
      bool isDark, String name, String gender,
      double height, double weight,
      String displayH, String displayW, String faceImageUrl) {
    return Container(
      padding: EdgeInsets.only(
        top:    MediaQuery.of(context).padding.top + AppSpacing.lg,
        left:   AppSpacing.screenHorizontal,
        right:  AppSpacing.screenHorizontal,
        bottom: AppSpacing.xxl,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: isDark
              ? [AppColors.darkSurfaceElevated.withOpacity(0.5),
                 AppColors.darkBackground]
              : [AppColors.lightSurfaceElevated, AppColors.lightBackground],
        ),
      ),
      child: Column(children: [
        // Avatar with glow
        GestureDetector(
          onTap: () => AppRoutes.push(context, AppRoutes.completeProfile),
          child: Stack(alignment: Alignment.center, children: [
            Container(
              width:  AppSizes.avatarXxl + 16,
              height: AppSizes.avatarXxl + 16,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [
                  AppColors.primaryBlue.withOpacity(0.3),
                  AppColors.primaryBlueDark.withOpacity(0.1),
                ]),
              ),
            ),
            Container(
              width:  AppSizes.avatarXxl,
              height: AppSizes.avatarXxl,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: faceImageUrl.isEmpty ? const LinearGradient(colors: [
                  AppColors.primaryBlueBright,
                  AppColors.primaryBlueDark,
                ], begin: Alignment.topLeft, end: Alignment.bottomRight) : null,
                border: Border.all(
                  color: isDark
                      ? AppColors.darkBackground
                      : AppColors.lightBackground,
                  width: 3,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryBlue.withOpacity(0.4),
                    blurRadius: 20, spreadRadius: 4,
                  ),
                ],
              ),
              child: faceImageUrl.isNotEmpty
                  ? ClipOval(
                      child: Image.network(
                        faceImageUrl,
                        // ValueKey on the full URL (which now includes ?v=timestamp
                        // from the backend) forces Flutter to create a new widget
                        // and a new cache entry every time the photo is updated.
                        key: ValueKey(faceImageUrl),
                        width:  AppSizes.avatarXxl,
                        height: AppSizes.avatarXxl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Icon(Icons.person_rounded,
                            color: Colors.white, size: AppSizes.avatarLg * 0.7),
                      ),
                    )
                  : Icon(Icons.person_rounded,
                      color: Colors.white, size: AppSizes.avatarLg * 0.7),
            ),
            // Edit badge
            Positioned(
              bottom: 6, right: 6,
              child: Container(
                width: 28, height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primaryBlue,
                  border: Border.all(
                    color: isDark ? AppColors.darkBackground : AppColors.lightBackground,
                    width: 2,
                  ),
                ),
                child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 14),
              ),
            ),
          ]),
        ),

        const SizedBox(height: AppSpacing.lg),

        // ── Real name ──
        Text(name,
            style: AppTextStyles.dark.headlineMedium.copyWith(
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            )),

        const SizedBox(height: AppSpacing.sm),

        // ── Real bio tags ──
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          children: [
            if (gender.isNotEmpty) _BioTag(label: gender, isDark: isDark),
            if (height > 0)
              _BioTag(label: displayH, isDark: isDark),
            if (weight > 0)
              _BioTag(label: displayW, isDark: isDark),
          ],
        ),
      ]),
    );
  }

  // ── Stats ──
  Widget _buildStats(
      bool isDark, int wardrobeCount, int savedCount, int eventsCount) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.15 : 0.04),
            blurRadius: AppConstants.shadowBlurMd, offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(children: [
        Expanded(
          child: _StatBox(
              value: '$wardrobeCount',
              label: AppStrings.wardrobeItems,
              isDark: isDark),
        ),
        _StatDivider(isDark: isDark),
        Expanded(
          child: _StatBox(
              value: '$savedCount',
              label: AppStrings.savedOutfits,
              isDark: isDark),
        ),
        _StatDivider(isDark: isDark),
        Expanded(
          child: _StatBox(
              value: '$eventsCount',
              label: AppStrings.events,
              isDark: isDark),
        ),
      ]),
    );
  }

  // ── Style Preferences ──
  Widget _buildStylePreferences(bool isDark, List<String> styles) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(AppStrings.stylePreferences,
                style: AppTextStyles.dark.titleSmall.copyWith(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                )),
            GestureDetector(
              onTap: () => AppRoutes.push(
                  context, AppRoutes.completeProfile),
              child: Text(AppStrings.edit,
                  style: AppTextStyles.dark.labelMedium.copyWith(
                    color: isDark
                        ? AppColors.primaryBlueLight
                        : AppColors.primaryBlue,
                  )),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        // ── Real style chips ──
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: styles.map((style) => Container(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [
                AppColors.primaryBlueBright,
                AppColors.primaryBlueDark,
              ]),
              borderRadius: BorderRadius.circular(AppRadius.full),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primaryBlue.withOpacity(0.3),
                  blurRadius: 6, offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(style,
                style: AppTextStyles.dark.labelMedium.copyWith(
                  color: Colors.white, fontWeight: FontWeight.w600,
                )),
          )).toList(),
        ),
      ]),
    );
  }

  // ── Quick Actions ──
  Widget _buildQuickActions(bool isDark, int savedCount) {
    final actions = [
      _QuickActionItem(
        label:     AppStrings.editProfile,
        subtitle:  AppStrings.updateProfile,
        icon:      Icons.edit_rounded,
        color:     const Color(0xFF00BFA5),
        onTap:     () => AppRoutes.push(
            context, AppRoutes.completeProfile),
        showArrow: true,
      ),
      _QuickActionItem(
        label:     AppStrings.savedOutfits,
        subtitle:  savedCount == 0
            ? 'No outfits saved yet'
            : '$savedCount outfits saved',
        icon:      Icons.favorite_rounded,
        color:     const Color(0xFF9C27B0),
        onTap:     () =>
            AppRoutes.push(context, AppRoutes.savedOutfits),
        showArrow: true,
      ),
      _QuickActionItem(
        label:     AppStrings.settings,
        subtitle:  AppStrings.customizeExp,
        icon:      Icons.settings_rounded,
        color:     AppColors.accentBlue,
        onTap:     () => AppRoutes.push(context, AppRoutes.settings),
        showArrow: true,
      ),
    ];

    return Column(children: [
      // Actions card
      Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        child: Column(
          children: List.generate(actions.length, (i) {
            final isLast = i == actions.length - 1;
            return Column(children: [
              _QuickActionTile(action: actions[i], isDark: isDark),
              if (!isLast)
                Divider(
                  color: isDark
                      ? AppColors.darkDivider
                      : AppColors.lightDivider,
                  height: 1, thickness: 1,
                  indent: AppSpacing.lg + 44 + AppSpacing.md,
                  endIndent: AppSpacing.lg,
                ),
            ]);
          }),
        ),
      ),

      const SizedBox(height: AppSpacing.lg),

      // ── Logout button ──
      GestureDetector(
        onTap: _handleLogout,
        child: Container(
          width: double.infinity,
          height: AppSizes.buttonHeightMd,
          decoration: BoxDecoration(
            color: AppColors.error.withOpacity(0.08),
            borderRadius: BorderRadius.circular(AppRadius.button),
            border: Border.all(
                color: AppColors.error.withOpacity(0.3)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.logout_rounded,
                  color: AppColors.error, size: AppSizes.iconSm),
              const SizedBox(width: AppSpacing.sm),
              Text(AppStrings.logout,
                  style: AppTextStyles.dark.button
                      .copyWith(color: AppColors.error)),
            ],
          ),
        ),
      ),
    ]);
  }
}

// ─────────────────────────────────────────────
// 🏷️ BIO TAG
// ─────────────────────────────────────────────
class _BioTag extends StatelessWidget {
  const _BioTag({required this.label, required this.isDark});
  final String label; final bool isDark;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.xs),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        child: Text(label,
            style: AppTextStyles.dark.labelSmall.copyWith(
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            )),
      );
}

// ─────────────────────────────────────────────
// 📊 STAT BOX
// ─────────────────────────────────────────────
class _StatBox extends StatelessWidget {
  const _StatBox(
      {required this.value, required this.label, required this.isDark});
  final String value; final String label; final bool isDark;

  @override
  Widget build(BuildContext context) => Column(children: [
        ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            colors: [AppColors.primaryBlueBright, AppColors.primaryBlueDark],
            begin: Alignment.topLeft, end: Alignment.bottomRight,
          ).createShader(bounds),
          child: Text(value, style: AppTextStyles.dark.profileStat),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(label,
            style: AppTextStyles.dark.profileStatLabel.copyWith(
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis),
      ]);
}

// ─────────────────────────────────────────────
// ➖ STAT DIVIDER
// ─────────────────────────────────────────────
class _StatDivider extends StatelessWidget {
  const _StatDivider({required this.isDark});
  final bool isDark;

  @override
  Widget build(BuildContext context) => Container(
        width: 1, height: 48,
        color: isDark ? AppColors.darkDivider : AppColors.lightDivider,
      );
}

// ─────────────────────────────────────────────
// ⚡ QUICK ACTION TILE
// ─────────────────────────────────────────────
class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile(
      {required this.action, required this.isDark});
  final _QuickActionItem action; final bool isDark;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: action.onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg, vertical: AppSpacing.md),
          child: Row(children: [
            Container(
              width: 44, height: 44,
              decoration: BoxDecoration(
                color: action.color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(action.icon,
                  color: action.color, size: AppSizes.iconMd),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(action.label,
                      style: AppTextStyles.dark.settingsLabel.copyWith(
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      )),
                  const SizedBox(height: 2),
                  Text(action.subtitle,
                      style: AppTextStyles.dark.caption.copyWith(
                        color: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted,
                      )),
                ],
              ),
            ),
            if (action.showArrow)
              Icon(Icons.chevron_right_rounded,
                  color: isDark
                      ? AppColors.darkTextMuted
                      : AppColors.lightTextMuted,
                  size: AppSizes.iconMd),
          ]),
        ),
      );
}

class _QuickActionItem {
  const _QuickActionItem({
    required this.label, required this.subtitle,
    required this.icon,  required this.color,
    required this.onTap, this.showArrow = true,
  });
  final String label; final String subtitle;
  final IconData icon; final Color color;
  final VoidCallback onTap; final bool showArrow;
}