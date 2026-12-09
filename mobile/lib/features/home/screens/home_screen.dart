import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:styleai/core/constants/app_colors.dart';
import 'package:styleai/core/constants/app_constants.dart';
import 'package:styleai/core/constants/app_text_styles.dart';
import 'package:styleai/core/routes/app_routes.dart';
import 'package:styleai/core/theme/app_theme.dart';
import 'package:styleai/core/utils/category_style.dart';
import 'package:styleai/models/event_model.dart';
import 'package:styleai/providers/app_state_provider.dart';
import 'package:styleai/shared/widgets/event_outfit_detail_sheet.dart';

/// StyleAI — Home Dashboard Screen
/// Reads real user, today's events and wardrobe from AppStateProvider.

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final appState = context.read<AppStateProvider>();
      appState.fetchWeather();
      // Trigger event-outfit recommendations if not yet loaded
      final uid = appState.user?.uid;
      if (uid != null) {
        appState.loadEventOutfits(uid);
      }
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return AppStrings.goodMorning;
    if (hour < 17) return AppStrings.goodAfternoon;
    return AppStrings.goodEvening;
  }

  // Format date e.g. "Friday, February 20, 2026"
  String get _formattedDate {
    final now = DateTime.now();
    const weekdays = ['Monday','Tuesday','Wednesday',
        'Thursday','Friday','Saturday','Sunday'];
    const months   = ['January','February','March','April','May',
        'June','July','August','September','October',
        'November','December'];
    return '${weekdays[now.weekday - 1]}, '
        '${months[now.month - 1]} ${now.day}, ${now.year}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark   = AppTheme.isDark(context);
    // ── Read real data from provider ──
    final appState      = context.watch<AppStateProvider>();
    final user          = appState.user;
    final todayEvents   = appState.todayEvents;
    // ignore: unused_local_variable
    final wardrobeCount = appState.wardrobeCount;
    final weather       = appState.weather;

    // Use real name or fallback
    final displayName = (user?.name.isNotEmpty == true)
        ? user!.name
        : 'there';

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
            // ── Header with REAL user name ──
            SliverToBoxAdapter(
              child: _buildHeader(isDark, displayName, weather),
            ),

            // ── Weather Card ──
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenHorizontal),
                child: _buildWeatherCard(isDark, weather, appState.isFetchingWeather),
              ),
            ),

            const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.sectionGap)),

            // ── Schedule header with REAL event count ──
            SliverToBoxAdapter(
              child: _buildScheduleHeader(isDark, todayEvents.length),
            ),

            const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.lg)),

            // ── Today's REAL events ──
            todayEvents.isEmpty
                ? SliverToBoxAdapter(
                    child: _buildNoEvents(isDark))
                : SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => Padding(
                        padding: EdgeInsets.only(
                          left:   AppSpacing.screenHorizontal,
                          right:  AppSpacing.screenHorizontal,
                          bottom: AppSpacing.itemGap,
                        ),
                        child: _EventCard(
                          event:  todayEvents[index],
                          isDark: isDark,
                        ),
                      ),
                      childCount: todayEvents.length,
                    ),
                  ),

            // ── Quick Actions with REAL counts ──
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenHorizontal),
                child: _buildQuickActions(
                    isDark, appState.savedOutfitsCount),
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
  Widget _buildHeader(bool isDark, String name, Map<String, dynamic>? weather) {
    return Container(
      padding: EdgeInsets.only(
        top:    MediaQuery.of(context).padding.top + AppSpacing.lg,
        left:   AppSpacing.screenHorizontal,
        right:  AppSpacing.screenHorizontal,
        bottom: AppSpacing.lg,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(children: [
                  Text('$_greeting, ',
                      style: AppTextStyles.dark.headlineSmall.copyWith(
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      )),
                  Text('$name!',
                      style: AppTextStyles.dark.headlineSmall.copyWith(
                        color: AppColors.primaryBlueLight,
                        fontWeight: FontWeight.w700,
                      )),
                ]),
                const SizedBox(height: AppSpacing.xs),
                Text(_formattedDate,
                    style: AppTextStyles.dark.bodySmall.copyWith(
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                    )),
                const SizedBox(height: AppSpacing.xs),
                Row(children: [
                  Icon(Icons.location_on_rounded,
                      size: AppSizes.iconXs,
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted),
                  const SizedBox(width: AppSpacing.xs),
                  Text(weather?['city'] as String? ?? 'Locating...',
                      style: AppTextStyles.dark.caption.copyWith(
                        color: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted,
                      )),
                ]),
              ],
            ),
          ),
          // Avatar
          _buildAvatar(context.read<AppStateProvider>().user),
        ],
      ),
    );
  }

  // ── Avatar: photo → initials → icon ──
  Widget _buildAvatar(user) {
    final faceUrl = user?.faceImageUrl as String? ?? '';
    final name    = user?.name as String? ?? '';

    // Build initials from name
    String initials = '';
    if (name.isNotEmpty) {
      final parts = name.trim().split(' ');
      initials = parts.length >= 2
          ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
          : parts[0][0].toUpperCase();
    }

    Widget child;
    if (faceUrl.isNotEmpty) {
      child = ClipOval(
        child: Image.network(
          faceUrl,
          width:  AppSizes.avatarMd,
          height: AppSizes.avatarMd,
          fit:    BoxFit.cover,
          errorBuilder: (_, __, ___) => _avatarFallback(initials),
        ),
      );
    } else {
      child = _avatarFallback(initials);
    }

    return Container(
      width:  AppSizes.avatarMd,
      height: AppSizes.avatarMd,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [AppColors.primaryBlueBright, AppColors.primaryBlueDark],
        ),
        border: Border.all(
            color: AppColors.primaryBlue.withOpacity(0.5),
            width: AppSizes.borderThick),
      ),
      child: child,
    );
  }

  Widget _avatarFallback(String initials) {
    if (initials.isNotEmpty) {
      return Center(
        child: Text(
          initials,
          style: AppTextStyles.dark.titleSmall.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
      );
    }
    return const Icon(Icons.person_rounded,
        color: Colors.white, size: AppSizes.iconMd);
  }

  // ── Weather Card ──
  Widget _buildWeatherCard(
      bool isDark, Map<String, dynamic>? weather, bool isLoading) {
    // Parse real values or use placeholders while loading
    final temp     = weather != null
        ? '${(weather['temperature'] as num).round()}°'
        : '--°';
    final desc     = weather != null
        ? _capitalise(weather['description'] as String? ?? '')
        : 'Fetching weather...';
    final humidity = weather != null
        ? '${weather['humidity']}%'
        : '--%';
    final windMs   = weather != null
        ? (weather['wind_speed'] as num).toDouble()
        : 0.0;
    final wind     = weather != null
        ? '${(windMs * 3.6).round()} km/h'
        : '-- km/h';
    final condition = weather?['condition'] as String? ?? '';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: isDark
              ? [AppColors.darkSurfaceElevated, AppColors.darkSurface]
              : [AppColors.lightSurface, AppColors.lightSurfaceElevated],
        ),
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.06),
            blurRadius: AppConstants.shadowBlurMd, offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(temp,
                  style: AppTextStyles.dark.weatherTemp.copyWith(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  )),
              const SizedBox(width: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: isLoading && weather == null
                    ? SizedBox(
                        width: 14, height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.5,
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.lightTextMuted,
                        ),
                      )
                    : Text(desc,
                        style: AppTextStyles.dark.bodySmall.copyWith(
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        )),
              ),
            ]),
            const SizedBox(height: AppSpacing.md),
            Row(children: [
              _WeatherStat(icon: Icons.water_drop_outlined,
                  label: 'Humidity', value: humidity, isDark: isDark),
              const SizedBox(width: AppSpacing.lg),
              _WeatherStat(icon: Icons.air_rounded,
                  label: 'Wind', value: wind, isDark: isDark),
            ]),
          ]),
        ),
        Container(
          width: 64, height: 64,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                _weatherColor(condition).withOpacity(0.3),
                _weatherColor(condition).withOpacity(0.08),
              ],
            ),
            border: Border.all(
                color: _weatherColor(condition).withOpacity(0.4),
                width: 1.5),
            boxShadow: [
              BoxShadow(
                color:      _weatherColor(condition).withOpacity(0.25),
                blurRadius: 16,
                spreadRadius: 2,
              ),
            ],
          ),
          child: _buildWeatherIcon(condition, _weatherColor(condition)),
        ),
      ]),
    );
  }

  String _capitalise(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  IconData _weatherIcon(String condition) {
    switch (condition.toLowerCase()) {
      case 'clear':        return Icons.wb_sunny_rounded;
      case 'clouds':       return Icons.cloud_rounded;
      case 'rain':
      case 'drizzle':      return Icons.cloud_rounded; // base; overridden by _buildWeatherIcon
      case 'thunderstorm': return Icons.bolt_rounded;
      case 'snow':         return Icons.ac_unit_rounded;
      case 'mist':
      case 'haze':
      case 'fog':
      case 'smoke':        return Icons.blur_on_rounded;
      case 'wind':         return Icons.air_rounded;
      default:             return Icons.wb_cloudy_rounded;
    }
  }

  Color _weatherColor(String condition) {
    switch (condition.toLowerCase()) {
      case 'clear':        return const Color(0xFFFBBF24); // amber
      case 'clouds':       return const Color(0xFF94A3B8); // slate
      case 'rain':         return const Color(0xFF38BDF8); // sky blue
      case 'drizzle':      return const Color(0xFF7DD3FC); // light blue
      case 'thunderstorm': return const Color(0xFFA78BFA); // violet
      case 'snow':         return const Color(0xFFBAE6FD); // ice blue
      case 'mist':
      case 'haze':
      case 'fog':
      case 'smoke':        return const Color(0xFF9CA3AF); // grey
      case 'wind':         return const Color(0xFF6EE7B7); // mint
      default:             return const Color(0xFF94A3B8); // slate
    }
  }

  // ── Weather icon widget — custom for rain/drizzle, standard otherwise ──
  Widget _buildWeatherIcon(String condition, Color color) {
    final c = condition.toLowerCase();
    if (c == 'rain' || c == 'drizzle') {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_rounded, color: color, size: 22),
          const SizedBox(height: 2),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.water_drop_rounded,
                  color: color.withOpacity(0.9), size: 7),
              const SizedBox(width: 3),
              Icon(Icons.water_drop_rounded,
                  color: color.withOpacity(0.6), size: 7),
              const SizedBox(width: 3),
              Icon(Icons.water_drop_rounded,
                  color: color.withOpacity(0.9), size: 7),
            ],
          ),
        ],
      );
    }
    return Icon(_weatherIcon(condition), color: color, size: 30);
  }

  // ── Schedule Header with REAL count ──
  Widget _buildScheduleHeader(bool isDark, int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(AppStrings.todaySchedule,
                style: AppTextStyles.dark.sectionHeader.copyWith(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                )),
            const SizedBox(height: AppSpacing.xs),
            Text(
              count == 0
                  ? 'No events today'
                  : '$count ${AppStrings.eventsPlanned}',
              style: AppTextStyles.dark.caption.copyWith(
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted,
              ),
            ),
          ]),
          GestureDetector(
            onTap: () => AppRoutes.push(context, AppRoutes.addEvent),
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md, vertical: AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.warning.withOpacity(0.1),
                borderRadius: BorderRadius.circular(AppRadius.full),
                border: Border.all(
                    color: AppColors.warning.withOpacity(0.5), width: 1.5),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.calendar_today_rounded,
                    color: AppColors.warning, size: AppSizes.iconSm),
                const SizedBox(width: AppSpacing.xs),
                Text(AppStrings.addEvent,
                    style: AppTextStyles.dark.buttonSmall
                        .copyWith(color: AppColors.warning)),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  // ── No events state ──
  Widget _buildNoEvents(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal,
          vertical: AppSpacing.xl),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.xl),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        child: Column(children: [
          Icon(Icons.event_available_rounded,
              size: AppSizes.iconXl,
              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
          const SizedBox(height: AppSpacing.md),
          Text('No events planned for today',
              style: AppTextStyles.dark.titleSmall.copyWith(
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              )),
          const SizedBox(height: AppSpacing.sm),
          Text('Add an event to get AI outfit recommendations',
              textAlign: TextAlign.center,
              style: AppTextStyles.dark.bodySmall.copyWith(
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted,
              )),
          const SizedBox(height: AppSpacing.lg),
          GestureDetector(
            onTap: () => AppRoutes.push(context, AppRoutes.addEvent),
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xxl, vertical: AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.warning.withOpacity(0.1),
                borderRadius: BorderRadius.circular(AppRadius.full),
                border: Border.all(
                    color: AppColors.warning.withOpacity(0.5), width: 1.5),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.calendar_today_rounded,
                    color: AppColors.warning, size: AppSizes.iconSm),
                const SizedBox(width: AppSpacing.xs),
                Text('Add Event',
                    style: AppTextStyles.dark.buttonSmall
                        .copyWith(color: AppColors.warning)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  // ── Quick Actions with REAL counts ──
  Widget _buildQuickActions(bool isDark, int savedOutfitsCount) {
    final actions = [
      _QuickAction(
        label:    'Add Clothing',
        subtitle: 'Add to wardrobe',
        icon:     Icons.dry_cleaning_outlined,
        color:    AppColors.primaryBlue,
        onTap:    () => AppRoutes.push(context, AppRoutes.addClothing),
      ),
      _QuickAction(
        label:    AppStrings.savedOutfits,
        subtitle: savedOutfitsCount == 0
            ? 'Save your first'
            : '$savedOutfitsCount saved',
        icon:     Icons.favorite_rounded,
        color:    const Color(0xFF9C27B0),
        onTap:    () => AppRoutes.push(context, AppRoutes.savedOutfits),
      ),
      _QuickAction(
        label:    'Edit Profile',
        subtitle: 'Update your profile',
        icon:     Icons.edit_rounded,
        color:    const Color(0xFF00BFA5),
        onTap:    () => AppRoutes.push(context, AppRoutes.editProfile),
      ),
      _QuickAction(
        label:    'Settings',
        subtitle: 'App preferences',
        icon:     Icons.settings_rounded,
        color:    AppColors.accentBlue,
        onTap:    () => AppRoutes.push(context, AppRoutes.settings),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.sectionGap),
        Text(AppStrings.quickActions,
            style: AppTextStyles.dark.sectionHeader.copyWith(
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            )),
        const SizedBox(height: AppSpacing.lg),
        GridView.count(
          crossAxisCount:   2,
          shrinkWrap:       true,
          physics:          const NeverScrollableScrollPhysics(),
          crossAxisSpacing: AppSpacing.md,
          mainAxisSpacing:  AppSpacing.md,
          childAspectRatio: 1.6,
          children: actions
              .map((a) => _QuickActionCard(action: a, isDark: isDark))
              .toList(),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
// 🌤️ WEATHER STAT
// ─────────────────────────────────────────────
class _WeatherStat extends StatelessWidget {
  const _WeatherStat({
    required this.icon, required this.label,
    required this.value, required this.isDark,
  });
  final IconData icon; final String label;
  final String value;  final bool isDark;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon,
                size: AppSizes.iconXs,
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted),
            const SizedBox(width: AppSpacing.xs),
            Text(label,
                style: AppTextStyles.dark.caption.copyWith(
                  color: isDark
                      ? AppColors.darkTextMuted
                      : AppColors.lightTextMuted,
                )),
          ]),
          const SizedBox(height: 2),
          Text(value,
              style: AppTextStyles.dark.labelMedium.copyWith(
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
                fontWeight: FontWeight.w600,
              )),
        ],
      );
}

// ─────────────────────────────────────────────
// 📅 EVENT CARD (Home)
// ─────────────────────────────────────────────
class _EventCard extends StatefulWidget {
  const _EventCard({required this.event, required this.isDark});
  final EventModel event;
  final bool       isDark;

  @override
  State<_EventCard> createState() => _EventCardState();
}

class _EventCardState extends State<_EventCard> {
  bool _whyExpanded        = false;
  int  _selectedShoeIndex  = 0;    // index into shoe_options
  bool _shoeIndexRestored  = false; // true once confirmed shoe index is restored

  Color get _color {
    final r = _titleIconAndColor(widget.event.title);
    if (r != null) return r.$2;
    switch (widget.event.formality) {
      case 'Business':
      case 'Formal':       return const Color(0xFF2D7DD2);
      case 'Smart Casual': return const Color(0xFF9C27B0);
      case 'Black Tie':    return const Color(0xFF212121);
      case 'Sporty':       return const Color(0xFFF97316);
      case 'Streetwear':   return const Color(0xFF9C27B0);
      case 'Bohemian':     return const Color(0xFF14B8A6);
      case 'Minimalist':   return const Color(0xFF64748B);
      default:             return const Color(0xFF4CAF50);
    }
  }

  IconData get _icon {
    final r = _titleIconAndColor(widget.event.title);
    if (r != null) return r.$1;
    switch (widget.event.formality) {
      case 'Business':
      case 'Formal':       return Icons.business_center_rounded;
      case 'Smart Casual': return Icons.restaurant_rounded;
      case 'Black Tie':    return Icons.celebration_rounded;
      case 'Sporty':       return Icons.fitness_center_rounded;
      case 'Streetwear':   return Icons.storefront_rounded;
      case 'Bohemian':     return Icons.nature_rounded;
      case 'Minimalist':   return Icons.crop_square_rounded;
      default:             return Icons.event_rounded;
    }
  }

  // ── Title keyword → (icon, color) ─────────────────────────────────────
  // Priority: title keywords first (most specific), then formality/activity
  // level. Returns null when no keyword matches so callers fall back to
  // the formality-based switch above.
  static (IconData, Color)? _titleIconAndColor(String title) {
    final t = title.toLowerCase();
    // ── Gym / fitness ──
    if (_has(t, ['gym', 'workout', 'weightlifting', 'lifting', 'crossfit', 'fitness', 'aerobics', 'exercise'])) {
      return (Icons.fitness_center_rounded, const Color(0xFFF97316));
    }
    // ── Yoga / mind-body ──
    if (_has(t, ['yoga', 'pilates', 'meditation', 'zumba'])) {
      return (Icons.self_improvement_rounded, const Color(0xFF8B5CF6));
    }
    // ── Running / cardio ──
    if (_has(t, ['running', 'jogging', 'marathon', 'sprint'])) {
      return (Icons.directions_run_rounded, const Color(0xFFF97316));
    }
    // ── Cycling ──
    if (_has(t, ['cycling', 'biking', 'bicycle', 'bike'])) {
      return (Icons.directions_bike_rounded, const Color(0xFFF97316));
    }
    // ── Swimming ──
    if (_has(t, ['swimming', 'swim'])) {
      return (Icons.pool_rounded, const Color(0xFF0EA5E9));
    }
    // ── Football / Soccer ──
    if (_has(t, ['football', 'soccer'])) {
      return (Icons.sports_soccer_rounded, const Color(0xFF22C55E));
    }
    // ── Basketball ──
    if (_has(t, ['basketball'])) {
      return (Icons.sports_basketball_rounded, const Color(0xFFF97316));
    }
    // ── Tennis / Badminton / Squash ──
    if (_has(t, ['tennis', 'badminton', 'squash'])) {
      return (Icons.sports_tennis_rounded, const Color(0xFFEAB308));
    }
    // ── Golf ──
    if (_has(t, ['golf'])) {
      return (Icons.golf_course_rounded, const Color(0xFF22C55E));
    }
    // ── Hiking / climbing ──
    if (_has(t, ['hiking', 'hike', 'trail', 'climbing', 'trekking'])) {
      return (Icons.terrain_rounded, const Color(0xFF84CC16));
    }
    // ── Boxing / martial arts ──
    if (_has(t, ['boxing', 'martial arts', 'karate', 'judo', 'kickboxing', 'wrestling'])) {
      return (Icons.sports_kabaddi_rounded, const Color(0xFFEF4444));
    }
    // ── Dancing ──
    if (_has(t, ['dancing', 'dance'])) {
      return (Icons.music_note_rounded, const Color(0xFFEC4899));
    }
    // ── Skiing / snowboarding ──
    if (_has(t, ['skiing', 'snowboard', 'ski'])) {
      return (Icons.downhill_skiing_rounded, const Color(0xFF0EA5E9));
    }
    // ── Beach / surfing ──
    if (_has(t, ['beach', 'surfing', 'surf'])) {
      return (Icons.beach_access_rounded, const Color(0xFF0EA5E9));
    }
    // ── Camping ──
    if (_has(t, ['camping', 'camp'])) {
      return (Icons.forest_rounded, const Color(0xFF22C55E));
    }
    // ── Park / picnic ──
    if (_has(t, ['park', 'picnic', 'garden'])) {
      return (Icons.park_rounded, const Color(0xFF22C55E));
    }
    // ── Wedding / ceremony ──
    if (_has(t, ['wedding', 'ceremony', 'marriage', 'engagement'])) {
      return (Icons.favorite_rounded, const Color(0xFFEC4899));
    }
    // ── Graduation ──
    if (_has(t, ['graduation', 'grad'])) {
      return (Icons.school_rounded, const Color(0xFF2D7DD2));
    }
    // ── Gala / prom / black tie ──
    if (_has(t, ['prom', 'gala', 'banquet', 'black tie', 'award'])) {
      return (Icons.star_rounded, const Color(0xFFEAB308));
    }
    // ── Interview ──
    if (_has(t, ['interview'])) {
      return (Icons.work_rounded, const Color(0xFF2D7DD2));
    }
    // ── Meeting / conference ──
    if (_has(t, ['meeting', 'conference', 'seminar', 'workshop'])) {
      return (Icons.groups_rounded, const Color(0xFF2D7DD2));
    }
    // ── Presentation / pitch ──
    if (_has(t, ['presentation', 'pitch'])) {
      return (Icons.present_to_all_rounded, const Color(0xFF2D7DD2));
    }
    // ── Networking ──
    if (_has(t, ['networking', 'network'])) {
      return (Icons.people_rounded, const Color(0xFF2D7DD2));
    }
    // ── Date / romantic ──
    if (_has(t, ['date', 'romantic'])) {
      return (Icons.favorite_border_rounded, const Color(0xFFEC4899));
    }
    // ── Dinner / brunch / restaurant ──
    if (_has(t, ['dinner', 'brunch', 'lunch', 'restaurant', 'dining'])) {
      return (Icons.restaurant_rounded, const Color(0xFFEAB308));
    }
    // ── Coffee ──
    if (_has(t, ['coffee', 'cafe'])) {
      return (Icons.local_cafe_rounded, const Color(0xFF92400E));
    }
    // ── BBQ / grill ──
    if (_has(t, ['bbq', 'barbeque', 'barbecue', 'grill'])) {
      return (Icons.outdoor_grill_rounded, const Color(0xFFEF4444));
    }
    // ── Party / birthday ──
    if (_has(t, ['party', 'birthday', 'celebration'])) {
      return (Icons.celebration_rounded, const Color(0xFF9C27B0));
    }
    // ── Nightlife / club ──
    if (_has(t, ['club', 'night out', 'nightclub', 'rave'])) {
      return (Icons.nightlife_rounded, const Color(0xFF9C27B0));
    }
    // ── Concert / show ──
    if (_has(t, ['concert', 'gig', 'live music'])) {
      return (Icons.music_note_rounded, const Color(0xFF9C27B0));
    }
    // ── Festival ──
    if (_has(t, ['festival', 'fair'])) {
      return (Icons.festival_rounded, const Color(0xFFEC4899));
    }
    // ── Shopping ──
    if (_has(t, ['shopping', 'mall'])) {
      return (Icons.shopping_bag_rounded, const Color(0xFFEC4899));
    }
    // ── Travel / flight ──
    if (_has(t, ['travel', 'trip', 'vacation', 'holiday', 'flight', 'airport'])) {
      return (Icons.flight_takeoff_rounded, const Color(0xFF0EA5E9));
    }
    // ── Road trip ──
    if (_has(t, ['road trip'])) {
      return (Icons.directions_car_rounded, const Color(0xFF64748B));
    }
    // ── Hangout / chill ──
    if (_has(t, ['hangout', 'hang out', 'hanging', 'chill'])) {
      return (Icons.people_rounded, const Color(0xFF22C55E));
    }
    return null;
  }

  static bool _has(String text, List<String> keywords) =>
      keywords.any((k) => text.contains(k));

  @override
  void didUpdateWidget(_EventCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If the confirmed outfit changed (new shoe confirmed, or undo),
    // allow the shoe index to be re-restored on the next build.
    if (oldWidget.event.confirmedOutfitIds.join(',') !=
        widget.event.confirmedOutfitIds.join(',')) {
      _shoeIndexRestored = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: widget.isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: widget.isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(widget.isDark ? 0.2 : 0.05),
            blurRadius: AppConstants.shadowBlurMd,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(children: [
        // ── Event info (tappable → edit event) ──
        GestureDetector(
          onTap: () => AppRoutes.push(
            context,
            AppRoutes.addEvent,
            arguments: widget.event,
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 36, height: 36,
                  decoration: BoxDecoration(
                    color: _color.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Icon(_icon, color: _color, size: AppSizes.iconSm),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(widget.event.title,
                        style: AppTextStyles.dark.titleSmall.copyWith(
                          color: widget.isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        )),
                    const SizedBox(height: AppSpacing.xs),
                    Row(children: [
                      Icon(Icons.access_time_rounded,
                          size: AppSizes.iconXs,
                          color: widget.isDark
                              ? AppColors.darkTextMuted
                              : AppColors.lightTextMuted),
                      const SizedBox(width: AppSpacing.xs),
                      Text(widget.event.timeRange,
                          style: AppTextStyles.dark.eventTime.copyWith(
                            color: widget.isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lightTextMuted,
                          )),
                    ]),
                  ]),
                ),
                // AI Ready badge
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [
                      AppColors.primaryBlueBright,
                      AppColors.primaryBlueDark,
                    ]),
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                  ),
                  child: Text('AI Ready',
                      style: AppTextStyles.dark.badge
                          .copyWith(color: Colors.white, fontSize: 9)),
                ),
              ]),
              const SizedBox(height: AppSpacing.md),
              // Tags
              Wrap(spacing: AppSpacing.xs, children: [
                _EventTag(label: widget.event.formality, isDark: widget.isDark),
                _EventTag(label: widget.event.environment, isDark: widget.isDark),
                _EventTag(label: '${widget.event.activityLevel} Activity', isDark: widget.isDark),
              ]),
            ]),
          ),
        ),

        Divider(
          color: widget.isDark ? AppColors.darkDivider : AppColors.lightDivider,
          height: 1, thickness: 1,
        ),

        // ── AI Outfit section ──
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Builder(builder: (ctx) {
            final appState  = ctx.watch<AppStateProvider>();
            final outfit    = appState.getEventOutfit(widget.event.id);
            final hasOutfit = outfit != null;
            final isLoading = appState.isLoadingEventOutfits && !hasOutfit;

            // Parse outfit data (flat shoe_options: {id, name, image_url, score})
            final allItems = hasOutfit
                ? (outfit['items'] as List? ?? [])
                    .cast<Map<String, dynamic>>()
                : <Map<String, dynamic>>[];
            final shoeOptions = hasOutfit
                ? (outfit['shoe_options'] as List? ?? [])
                    .cast<Map<String, dynamic>>()
                : <Map<String, dynamic>>[];

            // ── Restore confirmed shoe index on first load ────────────────
            // _selectedShoeIndex resets to 0 on every widget creation, but
            // the confirmed outfit may have been saved with a different shoe.
            // Find that shoe in shoeOptions and jump to it once.
            if (!_shoeIndexRestored &&
                appState.isEventConfirmed(widget.event.id) &&
                shoeOptions.isNotEmpty &&
                widget.event.confirmedOutfitIds.isNotEmpty) {
              final confirmedIds =
                  Set<String>.from(widget.event.confirmedOutfitIds);
              for (int i = 0; i < shoeOptions.length; i++) {
                final id = shoeOptions[i]['id'] as String?;
                if (id != null && confirmedIds.contains(id)) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                      setState(() {
                        _selectedShoeIndex = i;
                        _shoeIndexRestored = true;
                      });
                    }
                  });
                  break;
                }
              }
              // Mark restored even if no match found (avoids repeated scans).
              if (!_shoeIndexRestored) _shoeIndexRestored = true;
            }

            // Effective score follows selected shoe
            final effectiveScore = shoeOptions.isNotEmpty
                ? ((shoeOptions[_selectedShoeIndex
                        .clamp(0, shoeOptions.length - 1)]['score'] as num?)
                    ?.toDouble() ?? 0.0)
                : ((outfit?['score'] as num?)?.toDouble() ?? 0.0);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isLoading) ...[
                  Row(children: [
                    const SizedBox(
                      width: 14, height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        color: AppColors.primaryBlueLight,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text('Generating outfit…',
                        style: AppTextStyles.dark.bodySmall.copyWith(
                          color: widget.isDark
                              ? AppColors.darkTextMuted
                              : AppColors.lightTextMuted,
                        )),
                  ]),
                  const SizedBox(height: AppSpacing.md),
                ] else if (hasOutfit) ...[

                  // ── Outfit section header: label + refresh icon ──────────
                  Row(children: [
                    Text('AI Outfit',
                        style: AppTextStyles.dark.labelSmall.copyWith(
                          color: widget.isDark
                              ? AppColors.darkTextMuted
                              : AppColors.lightTextMuted,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        )),
                    const Spacer(),
                    // Refresh button — fetches a fresh recommendation for
                    // this event only (spinner shown while loading)
                    Consumer<AppStateProvider>(
                      builder: (ctx, ap, _) {
                        final reloading =
                            ap.isReloadingEventOutfit(widget.event.id);
                        return GestureDetector(
                          onTap: reloading
                              ? null
                              : () {
                                  final uid = ap.user?.uid;
                                  if (uid != null) {
                                    // Allow shoe index to re-restore after
                                    // the new pool loads — the confirmed shoe's
                                    // position in shoe_options may have shifted.
                                    setState(() {
                                      _selectedShoeIndex = 0;
                                      _shoeIndexRestored = false;
                                    });
                                    ap.reloadEventOutfit(
                                        uid, widget.event.id);
                                  }
                                },
                          child: Container(
                            width: 28, height: 28,
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlue.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                            child: reloading
                                ? const Padding(
                                    padding: EdgeInsets.all(6),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 1.5,
                                      color: AppColors.primaryBlueLight,
                                    ),
                                  )
                                : const Icon(Icons.refresh_rounded,
                                    size: 16,
                                    color: AppColors.primaryBlueLight),
                          ),
                        );
                      },
                    ),
                  ]),

                  // ── "Showing X of N matches" subtitle ───────────────
                  Builder(builder: (ctx) {
                    final ap2 = ctx.watch<AppStateProvider>();
                    final shown = ap2.eventOutfitCount(widget.event.id);
                    final total = ap2.eventPoolCount(widget.event.id);
                    if (total > shown && shown > 0) {
                      return Padding(
                        padding: const EdgeInsets.only(
                            top: 2, bottom: AppSpacing.sm),
                        child: Text(
                          'Showing $shown of $total matching outfits',
                          style: AppTextStyles.dark.labelSmall.copyWith(
                            fontSize: 10,
                            color: widget.isDark
                                ? AppColors.primaryBlueLight
                                    .withOpacity(0.65)
                                : AppColors.primaryBlue.withOpacity(0.6),
                          ),
                        ),
                      );
                    }
                    return const SizedBox(height: AppSpacing.sm);
                  }),

                  // ── Images row + score badge (tap → detail sheet) ──
                  GestureDetector(
                    onTap: () => _openOutfitDetail(outfit, shoeOptions),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _buildImagesRow(allItems, shoeOptions)),
                        const SizedBox(width: AppSpacing.md),
                        _buildScoreBadge(effectiveScore),
                      ],
                    ),
                  ),

                  // ── "Also works with" shoe selector ──
                  _buildShoeSelector(shoeOptions),

                  const SizedBox(height: AppSpacing.md),
                  // ── Navigation row: Try On  +  ‹ counter › ──────────────
                  Consumer<AppStateProvider>(
                    builder: (ctx, ap, _) {
                      final total        = ap.eventOutfitCount(widget.event.id);
                      final cur          = ap.eventOutfitIndex(widget.event.id);
                      final baseConfirmed = ap.isEventConfirmed(widget.event.id);

                      // "Confirmed" is only true when the currently selected
                      // shoe matches the shoe that was confirmed.  Switching to
                      // a different shoe alternative drops back to "I'm wearing
                      // this" so the user can re-confirm with the new shoe.
                      final confirmedIds =
                          Set<String>.from(widget.event.confirmedOutfitIds);
                      String? currentShoeId;
                      if (shoeOptions.isNotEmpty) {
                        final si = _selectedShoeIndex
                            .clamp(0, shoeOptions.length - 1);
                        currentShoeId =
                            shoeOptions[si]['id'] as String?;
                      }
                      final confirmed = baseConfirmed &&
                          (currentShoeId == null ||
                           confirmedIds.isEmpty ||
                           confirmedIds.contains(currentShoeId));
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Row 1: Try On  +  ← counter →
                          Row(children: [
                            Expanded(
                              child: _ActionBtn(
                                label: AppStrings.tryOn,
                                icon: Icons.accessibility_new_rounded,
                                primary: true,
                                isDark: widget.isDark,
                                onTap: () => ap.switchToTab(3),
                              ),
                            ),
                            // Back / Forward navigation — only if > 1 outfit
                            if (total > 1) ...[
                              const SizedBox(width: AppSpacing.sm),
                              _OutfitNavControl(
                                cur:    cur,
                                total:  total,
                                isDark: widget.isDark,
                                onPrev: () {
                                  ap.previousEventOutfit(widget.event.id);
                                  // Reset shoe to best option for the new outfit.
                                  // Also clear the restoration flag so navigating
                                  // back to the confirmed outfit re-restores its shoe.
                                  setState(() {
                                    _selectedShoeIndex = 0;
                                    _shoeIndexRestored = false;
                                  });
                                },
                                onNext: () {
                                  ap.nextEventOutfit(widget.event.id);
                                  setState(() {
                                    _selectedShoeIndex = 0;
                                    _shoeIndexRestored = false;
                                  });
                                },
                              ),
                            ],
                          ]),

                          // Row 2: "I'm wearing this" confirm button
                          const SizedBox(height: AppSpacing.sm),
                          _WearingThisBtn(
                            confirmed: confirmed,
                            isDark:    widget.isDark,
                            onUndoTap: () async {
                              final uid = ap.user?.uid;
                              if (uid == null) return;
                              final shouldUndo = await showDialog<bool>(
                                context: context,
                                builder: (_) => AlertDialog(
                                  title: const Text('Undo Confirmation?'),
                                  content: const Text(
                                    'Your outfit will be unconfirmed and '
                                    'available for other events again.',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, false),
                                      child: const Text('Cancel'),
                                    ),
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(context, true),
                                      child: Text('Undo',
                                          style: TextStyle(
                                              color: AppColors.error)),
                                    ),
                                  ],
                                ),
                              );
                              if (shouldUndo == true && context.mounted) {
                                await ap.clearEventOutfit(
                                    uid, widget.event.id);
                              }
                            },
                            onTap: () {
                              final uid = ap.user?.uid;
                              if (uid == null || confirmed) return;

                              // Collect item IDs (non-shoe items + selected shoe)
                              final outfit =
                                  ap.getEventOutfit(widget.event.id);
                              if (outfit == null) return;

                              final allItems =
                                  (outfit['items'] as List? ?? [])
                                      .cast<Map<String, dynamic>>();
                              final shoeOpts =
                                  (outfit['shoe_options'] as List? ?? [])
                                      .cast<Map<String, dynamic>>();

                              final nonShoeIds = allItems
                                  .where((i) =>
                                      (i['category'] as String?) != 'Shoes')
                                  .map((i) => (i['id'] as String?) ?? '')
                                  .where((id) => id.isNotEmpty)
                                  .toList();

                              String? shoeId;
                              if (shoeOpts.isNotEmpty) {
                                final idx = _selectedShoeIndex
                                    .clamp(0, shoeOpts.length - 1);
                                shoeId = shoeOpts[idx]['id'] as String?;
                              } else {
                                shoeId = allItems
                                    .where((i) =>
                                        (i['category'] as String?) == 'Shoes')
                                    .map((i) => (i['id'] as String?) ?? '')
                                    .where((id) => id.isNotEmpty)
                                    .firstOrNull;
                              }

                              final itemIds = [
                                ...nonShoeIds,
                                if (shoeId != null && shoeId.isNotEmpty)
                                  shoeId,
                              ];

                              ap.logWornOutfit(uid, widget.event.id, itemIds);
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ] else ...[
                  Text(
                    'Tap below to generate an AI outfit for this event',
                    style: AppTextStyles.dark.bodySmall.copyWith(
                      color: widget.isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _ActionBtn(
                    label: 'Get AI Outfit',
                    icon: Icons.auto_awesome_rounded,
                    primary: true,
                    isDark: widget.isDark,
                    onTap: () {
                      final ap = ctx.read<AppStateProvider>();
                      final uid = ap.user?.uid;
                      if (uid != null) ap.loadEventOutfits(uid);
                    },
                  ),
                ],

                // ── Why this outfit? ──
                const SizedBox(height: AppSpacing.sm),
                GestureDetector(
                  onTap: () => setState(() => _whyExpanded = !_whyExpanded),
                  child: Row(children: [
                    Text(AppStrings.whyThisOutfit,
                        style: AppTextStyles.dark.labelMedium
                            .copyWith(color: AppColors.primaryBlueLight)),
                    const SizedBox(width: AppSpacing.xs),
                    Icon(
                      _whyExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: AppColors.primaryBlueLight,
                      size: AppSizes.iconSm,
                    ),
                  ]),
                ),
                if (_whyExpanded) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(
                          color: AppColors.primaryBlue.withOpacity(0.2)),
                    ),
                    child: Text(
                      'Outfit recommended based on your '
                      '${widget.event.formality.toLowerCase()} event, '
                      '${widget.event.environment.toLowerCase()} environment, '
                      '${widget.event.activityLevel.toLowerCase()} activity '
                      'level, and current weather.',
                      style: AppTextStyles.dark.bodySmall.copyWith(
                        color: widget.isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                    ),
                  ),
                ],
              ],
            );
          }),
        ),
      ]),
    );
  }

  // ── Open outfit detail bottom sheet ──
  void _openOutfitDetail(
    Map<String, dynamic> outfit,
    List<Map<String, dynamic>> shoeOptions,
  ) {
    EventOutfitDetailSheet.show(
      context,
      outfit:           outfit,
      event:            widget.event,
      isDark:           widget.isDark,
      initialShoeIndex: _selectedShoeIndex,
      onShoeSelected:   (idx) {
        if (mounted) setState(() => _selectedShoeIndex = idx);
      },
    );
  }

  // ── Category display order (mirrors Discover screen) ──
  static const _kCategoryOrder = ['Tops', 'Bottoms', 'Shoes', 'Jackets'];
  static int _catRank(String cat) {
    final idx = _kCategoryOrder.indexOf(cat);
    return idx >= 0 ? idx : _kCategoryOrder.length;
  }

  List<Map<String, dynamic>> _sortItems(List<Map<String, dynamic>> items) =>
      [...items]..sort((a, b) => _catRank(a['category'] as String? ?? '')
          .compareTo(_catRank(b['category'] as String? ?? '')));

  // ── Item thumbnail (matches Discover _ItemThumbnail) ──
  Widget _thumb(Map<String, dynamic> item, double size) {
    final cat      = item['category']    as String? ?? '';
    final sub      = item['subcategory'] as String? ?? '';
    final imageUrl = (item['image_url'] ?? item['imageUrl'] ?? '') as String;
    final c        = CategoryStyle.colorOf(cat, sub);
    final ic       = CategoryStyle.iconOf(cat, sub);
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(
        color:        c.withOpacity(0.1),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border:       Border.all(color: c.withOpacity(0.3)),
      ),
      child: imageUrl.isNotEmpty
          ? ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md - 1),
              child: Image.network(imageUrl,
                  width: size, height: size, fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) =>
                      Center(child: Icon(ic, color: c, size: AppSizes.iconMd))),
            )
          : Center(child: Icon(ic, color: c, size: AppSizes.iconMd)),
    );
  }

  // ── Images row: all non-shoe items + selected shoe ──
  Widget _buildImagesRow(
    List<Map<String, dynamic>> allItems,
    List<Map<String, dynamic>> shoeOptions,
  ) {
    // Pick selected shoe from shoe_options[selectedIndex] or fall back to
    // the shoe that lives inside the items list itself.
    Map<String, dynamic>? shoeItem;
    if (shoeOptions.isNotEmpty) {
      final idx = _selectedShoeIndex.clamp(0, shoeOptions.length - 1);
      final opt = shoeOptions[idx];
      shoeItem = {
        'id':        opt['id']        ?? '',
        'category':  'Shoes',
        'name':      opt['name']      ?? '',
        'color':     opt['color']     ?? '',
        'image_url': opt['image_url'] ?? '',
      };
    } else {
      final matches = allItems.where(
          (i) => (i['category'] as String? ?? '') == 'Shoes');
      shoeItem = matches.isEmpty ? null : matches.first;
    }

    final nonShoe = allItems
        .where((i) => (i['category'] as String? ?? '') != 'Shoes')
        .toList();
    final displayItems = _sortItems([
      ...nonShoe,
      if (shoeItem != null) shoeItem,
    ]);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (int i = 0; i < displayItems.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.sm),
            _thumb(displayItems[i], 64),
          ],
        ],
      ),
    );
  }

  // ── Score badge (matches Discover _buildScoreBadge) ──
  Widget _buildScoreBadge(double score) {
    final s = score.round();
    final color = s >= 80
        ? AppColors.success
        : s >= 60
            ? AppColors.warning
            : AppColors.error;
    return Container(
      width: 48, height: 48,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [color.withOpacity(0.9), color],
        ),
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: [BoxShadow(
          color:      color.withOpacity(0.3),
          blurRadius: 8, offset: const Offset(0, 3),
        )],
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('$s',
            style: const TextStyle(
                color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
        const Text('AI', style: TextStyle(
            color: Colors.white70, fontSize: 9, fontWeight: FontWeight.w600)),
      ]),
    );
  }

  // ── "Also works with" shoe selector (matches Discover _buildShoeSelector) ──
  // Shows shoes[1..N] as alternatives; shoes[0] lives in the main images row.
  // Tapping an alternative selects it; tapping the selected tile reverts to best.
  Widget _buildShoeSelector(List<Map<String, dynamic>> shoeOptions) {
    if (shoeOptions.length <= 1) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.directions_walk_outlined,
                size: 12,
                color: widget.isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted),
            const SizedBox(width: 4),
            Text('Also works with',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: widget.isDark
                      ? AppColors.darkTextMuted
                      : AppColors.lightTextMuted,
                )),
            const Spacer(),
            // "↺ Best" reset button — only when an alternative is active
            if (_selectedShoeIndex != 0)
              GestureDetector(
                onTap: () => setState(() => _selectedShoeIndex = 0),
                child: const Row(children: [
                  Icon(Icons.refresh_rounded,
                      size: 11, color: AppColors.primaryBlue),
                  SizedBox(width: 3),
                  Text('Best',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryBlue,
                      )),
                ]),
              ),
          ]),
          const SizedBox(height: AppSpacing.sm),
          // Always shows shoes[1..N] — shoe[0] stays in the main images row
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (int i = 1; i < shoeOptions.length; i++) ...[
                  if (i > 1) const SizedBox(width: AppSpacing.sm),
                  _buildShoeTile(i, shoeOptions),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShoeTile(int index, List<Map<String, dynamic>> shoeOptions) {
    final isActive = index == _selectedShoeIndex;
    final opt = shoeOptions[index];
    final shoeItem = {
      'id':        opt['id']        ?? '',
      'category':  'Shoes',
      'name':      opt['name']      ?? '',
      'color':     opt['color']     ?? '',
      'image_url': opt['image_url'] ?? '',
    };
    return GestureDetector(
      onTap: () => setState(() =>
          _selectedShoeIndex = isActive ? 0 : index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(2.0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.md + 2),
          border: Border.all(
            color: isActive ? AppColors.primaryBlue : Colors.transparent,
            width: 2.0,
          ),
        ),
        child: _thumb(shoeItem, 52),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// 🏷️ EVENT TAG
// ─────────────────────────────────────────────
class _EventTag extends StatelessWidget {
  const _EventTag({required this.label, required this.isDark});
  final String label; final bool isDark;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm, vertical: 2),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSurfaceElevated
              : AppColors.lightSurfaceElevated,
          borderRadius: BorderRadius.circular(AppRadius.xs),
          border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: AppSizes.borderThin,
          ),
        ),
        child: Text(label,
            style: AppTextStyles.dark.caption.copyWith(
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            )),
      );
}

// ─────────────────────────────────────────────
// 👗 ACTION BUTTON
// ─────────────────────────────────────────────
class _ActionBtn extends StatelessWidget {
  const _ActionBtn({
    required this.label, required this.icon,
    required this.primary, required this.isDark,
    required this.onTap,
  });
  final String label; final IconData icon;
  final bool primary; final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: AppSizes.buttonHeightSm,
          decoration: BoxDecoration(
            gradient: primary
                ? const LinearGradient(colors: [
                    AppColors.primaryBlueBright,
                    AppColors.primaryBlueDark,
                  ])
                : null,
            color: primary
                ? null
                : (isDark
                    ? AppColors.darkSurfaceElevated
                    : AppColors.lightSurfaceElevated),
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: primary
                ? null
                : Border.all(
                    color: isDark
                        ? AppColors.darkBorder
                        : AppColors.lightBorder),
            boxShadow: primary
                ? [BoxShadow(
                    color: AppColors.primaryBlue.withOpacity(0.3),
                    blurRadius: 8, offset: const Offset(0, 3))]
                : null,
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon,
                size: AppSizes.iconXs,
                color: primary
                    ? Colors.white
                    : (isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary)),
            const SizedBox(width: AppSpacing.xs),
            Text(label,
                style: AppTextStyles.dark.buttonSmall.copyWith(
                  color: primary
                      ? Colors.white
                      : (isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary),
                )),
          ]),
        ),
      );
}

// ─────────────────────────────────────────────
// ⚡ QUICK ACTION CARD
// ─────────────────────────────────────────────
class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({required this.action, required this.isDark});
  final _QuickAction action; final bool isDark;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: action.onTap,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
                blurRadius: AppConstants.shadowBlurSm,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(children: [
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                color: action.color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(action.icon,
                  color: action.color, size: AppSizes.iconMd),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(action.label,
                      style: AppTextStyles.dark.labelLarge.copyWith(
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                        fontSize: 12,
                      ),
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(action.subtitle,
                      style: AppTextStyles.dark.caption.copyWith(
                        color: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ]),
        ),
      );
}

class _QuickAction {
  const _QuickAction({
    required this.label, required this.subtitle,
    required this.icon,  required this.color,
    required this.onTap,
  });
  final String label; final String subtitle;
  final IconData icon; final Color color;
  final VoidCallback onTap;
}

// ─────────────────────────────────────────────
// ◀ OUTFIT NAVIGATION CONTROL  ▶
// Back / counter / forward for cycling outfit candidates.
// ─────────────────────────────────────────────
class _OutfitNavControl extends StatelessWidget {
  const _OutfitNavControl({
    required this.cur,
    required this.total,
    required this.isDark,
    required this.onPrev,
    required this.onNext,
  });

  final int            cur;
  final int            total;
  final bool           isDark;
  final VoidCallback   onPrev;
  final VoidCallback   onNext;

  @override
  Widget build(BuildContext context) {
    final canGoBack = cur > 1;
    final borderCol = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final mutedCol  = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return Container(
      height: AppSizes.buttonHeightSm,
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.darkSurfaceElevated
            : AppColors.lightSurfaceElevated,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: borderCol),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ← Prev
          GestureDetector(
            onTap: canGoBack ? onPrev : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Icon(
                Icons.chevron_left_rounded,
                size: 18,
                color: canGoBack ? AppColors.primaryBlue : mutedCol,
              ),
            ),
          ),
          // counter  e.g. "2 / 5"
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              '$cur / $total',
              style: TextStyle(
                fontSize:   10,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
          ),
          // → Next
          GestureDetector(
            onTap: onNext,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.primaryBlue,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// ✓  "I'M WEARING THIS" CONFIRM BUTTON
// ─────────────────────────────────────────────
class _WearingThisBtn extends StatelessWidget {
  const _WearingThisBtn({
    required this.confirmed,
    required this.isDark,
    required this.onTap,
    this.onUndoTap,
  });

  final bool          confirmed;
  final bool          isDark;
  final VoidCallback  onTap;
  /// Called when the user taps the button while the outfit is already confirmed.
  /// Shows an undo flow. If null, the button is disabled when confirmed.
  final VoidCallback? onUndoTap;

  @override
  Widget build(BuildContext context) {
    final color = confirmed ? AppColors.success : AppColors.warning;
    return GestureDetector(
      onTap: confirmed ? onUndoTap : onTap,
      child: Container(
        height: 36,
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: color.withOpacity(confirmed ? 0.5 : 0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              confirmed
                  ? Icons.check_circle_rounded
                  : Icons.checkroom_rounded,
              size:  14,
              color: color,
            ),
            const SizedBox(width: 6),
            Text(
              confirmed ? 'Outfit Confirmed ✓' : "I'm wearing this",
              style: AppTextStyles.dark.buttonSmall.copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}
