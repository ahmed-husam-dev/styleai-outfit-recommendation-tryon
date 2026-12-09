import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:styleai/core/constants/app_colors.dart';
import 'package:styleai/core/constants/app_constants.dart';
import 'package:styleai/core/constants/app_text_styles.dart';
import 'package:styleai/core/routes/app_routes.dart';
import 'package:styleai/core/theme/app_theme.dart';
import 'package:styleai/models/event_model.dart';
import 'package:styleai/providers/app_state_provider.dart';

/// StyleAI — Calendar Screen
/// Reads real events from AppStateProvider.

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double>   _fadeAnim;

  DateTime _focusedMonth = DateTime(
      DateTime.now().year, DateTime.now().month);
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
        vsync: this, duration: AppDurations.slow);
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  String get _monthTitle {
    const months = [
      'January','February','March','April','May','June',
      'July','August','September','October','November','December',
    ];
    return '${months[_focusedMonth.month - 1]} ${_focusedMonth.year}';
  }

  String get _selectedDateLabel {
    const months = [
      'January','February','March','April','May','June',
      'July','August','September','October','November','December',
    ];
    return '${months[_selectedDate.month - 1]} ${_selectedDate.day}, ${_selectedDate.year}';
  }

  List<DateTime> get _daysInMonth {
    final first = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final last  = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0);
    final days  = <DateTime>[];
    final startWeekday = (first.weekday - 1) % 7;
    for (int i = startWeekday; i > 0; i--) {
      days.add(first.subtract(Duration(days: i)));
    }
    for (int i = 0; i < last.day; i++) {
      days.add(DateTime(first.year, first.month, i + 1));
    }
    while (days.length % 7 != 0) {
      days.add(days.last.add(const Duration(days: 1)));
    }
    return days;
  }

  @override
  Widget build(BuildContext context) {
    final isDark   = AppTheme.isDark(context);
    // ── Read real events from provider ──
    final appState = context.watch<AppStateProvider>();
    final selectedEvents = appState.eventsForDate(_selectedDate);
    final datesWithEvents = appState.datesWithEvents;

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _buildHeader(isDark)),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screenHorizontal),
                child: _buildCalendarCard(isDark, datesWithEvents),
              ),
            ),

            const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.sectionGap)),

            // ── Selected date header with REAL event count ──
            SliverToBoxAdapter(
              child: _buildDateHeader(
                  isDark, selectedEvents.length),
            ),

            const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.lg)),

            // ── Real events list ──
            selectedEvents.isEmpty
                ? SliverToBoxAdapter(
                    child: _buildEmptyEvents(isDark))
                : SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => Padding(
                        padding: EdgeInsets.only(
                          left:   AppSpacing.screenHorizontal,
                          right:  AppSpacing.screenHorizontal,
                          bottom: AppSpacing.itemGap,
                        ),
                        child: GestureDetector(
                          onTap: () => AppRoutes.push(
                            context, AppRoutes.addEvent,
                            arguments: selectedEvents[index],
                          ),
                          child: _EventCard(
                            event:    selectedEvents[index],
                            isDark:   isDark,
                            onDelete: () => _confirmDelete(
                                context, selectedEvents[index]),
                          ),
                        ),
                      ),
                      childCount: selectedEvents.length,
                    ),
                  ),

            const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.huge)),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    return Container(
      padding: EdgeInsets.only(
        top:    MediaQuery.of(context).padding.top + AppSpacing.lg,
        left:   AppSpacing.screenHorizontal,
        right:  AppSpacing.screenHorizontal,
        bottom: AppSpacing.lg,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(AppStrings.calendar,
                style: AppTextStyles.dark.headlineSmall.copyWith(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                )),
            const SizedBox(height: AppSpacing.xs),
            Text(AppStrings.planEvents,
                style: AppTextStyles.dark.bodySmall.copyWith(
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                )),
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
                Text(AppStrings.addNewEvent,
                    style: AppTextStyles.dark.buttonSmall
                        .copyWith(color: AppColors.warning)),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarCard(bool isDark, Set<String> datesWithEvents) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.06),
            blurRadius: AppConstants.shadowBlurMd,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(children: [
        _buildMonthNav(isDark),
        const SizedBox(height: AppSpacing.lg),
        _buildWeekdayLabels(isDark),
        const SizedBox(height: AppSpacing.sm),
        _buildDayGrid(isDark, datesWithEvents),
      ]),
    );
  }

  Widget _buildMonthNav(bool isDark) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        GestureDetector(
          onTap: () => setState(() => _focusedMonth =
              DateTime(_focusedMonth.year, _focusedMonth.month - 1)),
          child: _navBtn(isDark, Icons.chevron_left_rounded),
        ),
        Text(_monthTitle,
            style: AppTextStyles.dark.titleMedium.copyWith(
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            )),
        GestureDetector(
          onTap: () => setState(() => _focusedMonth =
              DateTime(_focusedMonth.year, _focusedMonth.month + 1)),
          child: _navBtn(isDark, Icons.chevron_right_rounded),
        ),
      ],
    );
  }

  Widget _navBtn(bool isDark, IconData icon) => Container(
        width: 32, height: 32,
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkSurfaceElevated
              : AppColors.lightSurfaceElevated,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        child: Icon(icon,
            color: isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary,
            size: AppSizes.iconSm),
      );

  Widget _buildWeekdayLabels(bool isDark) {
    const days = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
    return Row(
      children: days.map((d) => Expanded(
        child: Center(
          child: Text(d,
              style: AppTextStyles.dark.labelSmall.copyWith(
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted,
              )),
        ),
      )).toList(),
    );
  }

  Widget _buildDayGrid(bool isDark, Set<String> datesWithEvents) {
    final days  = _daysInMonth;
    final today = DateTime.now();
    final rows  = (days.length / 7).ceil();

    return Column(
      children: List.generate(rows, (rowIndex) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
        child: Row(
          children: List.generate(7, (colIndex) {
            final date = days[rowIndex * 7 + colIndex];
            final isCurrentMonth = date.month == _focusedMonth.month;
            final isSelected = date.year  == _selectedDate.year &&
                               date.month == _selectedDate.month &&
                               date.day   == _selectedDate.day;
            final isToday = date.year  == today.year &&
                            date.month == today.month &&
                            date.day   == today.day;
            // ── Real event dot check ──
            final key = '${date.year}-'
                '${date.month.toString().padLeft(2, '0')}-'
                '${date.day.toString().padLeft(2, '0')}';
            final hasEvent = isCurrentMonth && datesWithEvents.contains(key);

            return Expanded(
              child: GestureDetector(
                onTap: isCurrentMonth
                    ? () => setState(() => _selectedDate = date)
                    : null,
                child: _DayCell(
                  date:           date,
                  isCurrentMonth: isCurrentMonth,
                  isSelected:     isSelected,
                  isToday:        isToday,
                  hasEvent:       hasEvent,
                  isDark:         isDark,
                ),
              ),
            );
          }),
        ),
      )),
    );
  }

  Widget _buildDateHeader(bool isDark, int eventCount) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_selectedDateLabel,
                style: AppTextStyles.dark.sectionHeader.copyWith(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                )),
            const SizedBox(height: AppSpacing.xs),
            Text(
              eventCount == 0
                  ? 'No events'
                  : '$eventCount ${AppStrings.eventsPlanned}',
              style: AppTextStyles.dark.caption.copyWith(
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted,
              ),
            ),
          ]),
        ],
      ),
    );
  }

  Widget _buildEmptyEvents(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal,
          vertical: AppSpacing.xxl),
      child: Center(
        child: Column(children: [
          Container(
            width: 64, height: 64,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkSurfaceElevated
                  : AppColors.lightSurfaceElevated,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.event_note_rounded,
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted,
                size: AppSizes.iconLg),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('No events for this day',
              style: AppTextStyles.dark.titleSmall.copyWith(
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              )),
          const SizedBox(height: AppSpacing.sm),
          Text('Tap "Add New Event" above to plan\nyour day and get AI outfit recommendations',
              textAlign: TextAlign.center,
              style: AppTextStyles.dark.bodySmall.copyWith(
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted,
              )),
        ]),
      ),
    );
  }


  void _confirmDelete(BuildContext context, EventModel event) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Event'),
        content: Text('Remove "${event.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.read<AppStateProvider>().removeEvent(event.id);
              // removeEvent is async fire-and-forget — no await needed here
            },
            child: const Text('Remove',
                style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// 📅 DAY CELL
// ─────────────────────────────────────────────
class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.isCurrentMonth,
    required this.isSelected,
    required this.isToday,
    required this.hasEvent,
    required this.isDark,
  });
  final DateTime date;
  final bool isCurrentMonth, isSelected, isToday, hasEvent, isDark;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: AppSizes.calendarCell + 8,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        AnimatedContainer(
          duration: AppDurations.fast,
          width: AppSizes.calendarCell,
          height: AppSizes.calendarCell,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: isSelected
                ? const LinearGradient(colors: [
                    AppColors.primaryBlueBright,
                    AppColors.primaryBlueDark,
                  ])
                : null,
            color: isSelected
                ? null
                : isToday
                    ? AppColors.primaryBlue.withOpacity(0.15)
                    : Colors.transparent,
            border: isToday && !isSelected
                ? Border.all(
                    color: AppColors.primaryBlue.withOpacity(0.5),
                    width: AppSizes.borderNormal)
                : null,
            boxShadow: isSelected
                ? [BoxShadow(
                    color: AppColors.primaryBlue.withOpacity(0.4),
                    blurRadius: 8, offset: const Offset(0, 2))]
                : null,
          ),
          child: Center(
            child: Text('${date.day}',
                style: AppTextStyles.dark.labelMedium.copyWith(
                  color: isSelected
                      ? Colors.white
                      : isToday
                          ? AppColors.primaryBlueLight
                          : isCurrentMonth
                              ? (isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary)
                              : (isDark
                                  ? AppColors.darkTextDisabled
                                  : AppColors.lightTextDisabled),
                  fontWeight: isSelected || isToday
                      ? FontWeight.w700
                      : FontWeight.w400,
                )),
          ),
        ),
        const SizedBox(height: 3),
        // ── Real event dot ──
        AnimatedContainer(
          duration: AppDurations.fast,
          width:  hasEvent ? 4 : 0,
          height: hasEvent ? 4 : 0,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isSelected
                ? Colors.white.withOpacity(0.8)
                : AppColors.primaryBlue,
          ),
        ),
      ]),
    );
  }
}

// ─────────────────────────────────────────────
// 📋 EVENT CARD
// ─────────────────────────────────────────────
class _EventCard extends StatelessWidget {
  const _EventCard({
    required this.event,
    required this.isDark,
    required this.onDelete,
  });
  final EventModel   event;
  final bool         isDark;
  final VoidCallback onDelete;

  Color get _color {
    final r = _titleIconAndColor(event.title);
    if (r != null) return r.$2;
    switch (event.formality) {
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
    final r = _titleIconAndColor(event.title);
    if (r != null) return r.$1;
    switch (event.formality) {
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
  static (IconData, Color)? _titleIconAndColor(String title) {
    final t = title.toLowerCase();
    if (_has(t, ['gym', 'workout', 'weightlifting', 'lifting', 'crossfit', 'fitness', 'aerobics', 'exercise'])) {
      return (Icons.fitness_center_rounded, const Color(0xFFF97316));
    }
    if (_has(t, ['yoga', 'pilates', 'meditation', 'zumba'])) {
      return (Icons.self_improvement_rounded, const Color(0xFF8B5CF6));
    }
    if (_has(t, ['running', 'jogging', 'marathon', 'sprint'])) {
      return (Icons.directions_run_rounded, const Color(0xFFF97316));
    }
    if (_has(t, ['cycling', 'biking', 'bicycle', 'bike'])) {
      return (Icons.directions_bike_rounded, const Color(0xFFF97316));
    }
    if (_has(t, ['swimming', 'swim'])) {
      return (Icons.pool_rounded, const Color(0xFF0EA5E9));
    }
    if (_has(t, ['football', 'soccer'])) {
      return (Icons.sports_soccer_rounded, const Color(0xFF22C55E));
    }
    if (_has(t, ['basketball'])) {
      return (Icons.sports_basketball_rounded, const Color(0xFFF97316));
    }
    if (_has(t, ['tennis', 'badminton', 'squash'])) {
      return (Icons.sports_tennis_rounded, const Color(0xFFEAB308));
    }
    if (_has(t, ['golf'])) {
      return (Icons.golf_course_rounded, const Color(0xFF22C55E));
    }
    if (_has(t, ['hiking', 'hike', 'trail', 'climbing', 'trekking'])) {
      return (Icons.terrain_rounded, const Color(0xFF84CC16));
    }
    if (_has(t, ['boxing', 'martial arts', 'karate', 'judo', 'kickboxing', 'wrestling'])) {
      return (Icons.sports_kabaddi_rounded, const Color(0xFFEF4444));
    }
    if (_has(t, ['dancing', 'dance'])) {
      return (Icons.music_note_rounded, const Color(0xFFEC4899));
    }
    if (_has(t, ['skiing', 'snowboard', 'ski'])) {
      return (Icons.downhill_skiing_rounded, const Color(0xFF0EA5E9));
    }
    if (_has(t, ['beach', 'surfing', 'surf'])) {
      return (Icons.beach_access_rounded, const Color(0xFF0EA5E9));
    }
    if (_has(t, ['camping', 'camp'])) {
      return (Icons.forest_rounded, const Color(0xFF22C55E));
    }
    if (_has(t, ['park', 'picnic', 'garden'])) {
      return (Icons.park_rounded, const Color(0xFF22C55E));
    }
    if (_has(t, ['wedding', 'ceremony', 'marriage', 'engagement'])) {
      return (Icons.favorite_rounded, const Color(0xFFEC4899));
    }
    if (_has(t, ['graduation', 'grad'])) {
      return (Icons.school_rounded, const Color(0xFF2D7DD2));
    }
    if (_has(t, ['prom', 'gala', 'banquet', 'black tie', 'award'])) {
      return (Icons.star_rounded, const Color(0xFFEAB308));
    }
    if (_has(t, ['interview'])) {
      return (Icons.work_rounded, const Color(0xFF2D7DD2));
    }
    if (_has(t, ['meeting', 'conference', 'seminar', 'workshop'])) {
      return (Icons.groups_rounded, const Color(0xFF2D7DD2));
    }
    if (_has(t, ['presentation', 'pitch'])) {
      return (Icons.present_to_all_rounded, const Color(0xFF2D7DD2));
    }
    if (_has(t, ['networking', 'network'])) {
      return (Icons.people_rounded, const Color(0xFF2D7DD2));
    }
    if (_has(t, ['date', 'romantic'])) {
      return (Icons.favorite_border_rounded, const Color(0xFFEC4899));
    }
    if (_has(t, ['dinner', 'brunch', 'lunch', 'restaurant', 'dining'])) {
      return (Icons.restaurant_rounded, const Color(0xFFEAB308));
    }
    if (_has(t, ['coffee', 'cafe'])) {
      return (Icons.local_cafe_rounded, const Color(0xFF92400E));
    }
    if (_has(t, ['bbq', 'barbeque', 'barbecue', 'grill'])) {
      return (Icons.outdoor_grill_rounded, const Color(0xFFEF4444));
    }
    if (_has(t, ['party', 'birthday', 'celebration'])) {
      return (Icons.celebration_rounded, const Color(0xFF9C27B0));
    }
    if (_has(t, ['club', 'night out', 'nightclub', 'rave'])) {
      return (Icons.nightlife_rounded, const Color(0xFF9C27B0));
    }
    if (_has(t, ['concert', 'gig', 'live music'])) {
      return (Icons.music_note_rounded, const Color(0xFF9C27B0));
    }
    if (_has(t, ['festival', 'fair'])) {
      return (Icons.festival_rounded, const Color(0xFFEC4899));
    }
    if (_has(t, ['shopping', 'mall'])) {
      return (Icons.shopping_bag_rounded, const Color(0xFFEC4899));
    }
    if (_has(t, ['travel', 'trip', 'vacation', 'holiday', 'flight', 'airport'])) {
      return (Icons.flight_takeoff_rounded, const Color(0xFF0EA5E9));
    }
    if (_has(t, ['road trip'])) {
      return (Icons.directions_car_rounded, const Color(0xFF64748B));
    }
    if (_has(t, ['hangout', 'hang out', 'hanging', 'chill'])) {
      return (Icons.people_rounded, const Color(0xFF22C55E));
    }
    return null;
  }

  static bool _has(String text, List<String> keywords) =>
      keywords.any((k) => text.contains(k));

  @override
  Widget build(BuildContext context) {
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
            blurRadius: AppConstants.shadowBlurSm,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(children: [
        // Left color bar
        Container(
          width: 4, height: 52,
          decoration: BoxDecoration(
            color: _color,
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        // Icon
        Container(
          width: 40, height: 40,
          decoration: BoxDecoration(
            color: _color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Icon(_icon, color: _color, size: AppSizes.iconSm),
        ),
        const SizedBox(width: AppSpacing.md),
        // Info
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(event.title,
                style: AppTextStyles.dark.titleSmall.copyWith(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                )),
            const SizedBox(height: AppSpacing.xs),
            Row(children: [
              Icon(Icons.access_time_rounded,
                  size: AppSizes.iconXs,
                  color: isDark
                      ? AppColors.darkTextMuted
                      : AppColors.lightTextMuted),
              const SizedBox(width: AppSpacing.xs),
              Text(event.timeRange,
                  style: AppTextStyles.dark.eventTime.copyWith(
                    color: isDark
                        ? AppColors.darkTextMuted
                        : AppColors.lightTextMuted,
                  )),
            ]),
          ]),
        ),
        // Type badge + delete
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
              decoration: BoxDecoration(
                color: _color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(AppRadius.full),
                border: Border.all(color: _color.withOpacity(0.3)),
              ),
              child: Text(event.formality,
                  style: AppTextStyles.dark.labelSmall
                      .copyWith(color: _color)),
            ),
            const SizedBox(height: AppSpacing.sm),
            GestureDetector(
              onTap: onDelete,
              child: Icon(Icons.delete_outline_rounded,
                  size: AppSizes.iconSm,
                  color: isDark
                      ? AppColors.darkTextMuted
                      : AppColors.lightTextMuted),
            ),
          ],
        ),
      ]),
    );
  }
}