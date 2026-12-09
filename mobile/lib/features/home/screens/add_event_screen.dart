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

/// StyleAI — Add New Event Screen
/// Saves real EventModel to AppStateProvider.

class AddEventScreen extends StatefulWidget {
  const AddEventScreen({super.key, this.event});

  /// If non-null, the screen is in **edit** mode.
  final EventModel? event;

  @override
  State<AddEventScreen> createState() => _AddEventScreenState();
}

class _AddEventScreenState extends State<AddEventScreen>
    with SingleTickerProviderStateMixin {
  final _formKey         = GlobalKey<FormState>();
  final _titleController = TextEditingController();

  DateTime  _selectedDate   = DateTime.now();
  TimeOfDay _startTime      = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _endTime        = const TimeOfDay(hour: 10, minute: 0);
  String    _formality      = '';
  String    _activityLevel  = '';
  String    _environment    = '';
  bool      _isLoading           = false;
  bool      _showAttributeErrors = false;
  int       _selectedShoeIndex   = 0;  // index into shoe_options for confirmed card

  bool get _isEditing => widget.event != null;

  static const List<String> _formalityOptions  =
      ['Casual', 'Formal', 'Sporty', 'Streetwear', 'Bohemian', 'Minimalist'];
  static const List<String> _activityOptions   =
      ['Low', 'Medium', 'High'];
  static const List<String> _environmentOptions =
      ['Indoor', 'Outdoor', 'Both'];

  late AnimationController _animController;
  late Animation<double>   _fadeAnim;
  late Animation<double>   _slideAnim;

  @override
  void initState() {
    super.initState();

    // Pre-fill fields when editing
    final e = widget.event;
    if (e != null) {
      _titleController.text = e.title;
      _selectedDate         = e.date;
      _formality                = e.formality;
      _activityLevel            = e.activityLevel;
      _environment              = e.environment;
      _startTime                = _parseTime(e.startTime);
      _endTime                  = _parseTime(e.endTime);
    }

    _animController = AnimationController(
        vsync: this, duration: AppDurations.medium);
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _slideAnim = Tween<double>(begin: 32.0, end: 0.0).animate(
        CurvedAnimation(
            parent: _animController, curve: Curves.easeOutCubic));
    _animController.forward();
  }

  TimeOfDay _parseTime(String time) {
    final parts = time.split(':');
    return TimeOfDay(
      hour:   int.tryParse(parts[0]) ?? 0,
      minute: int.tryParse(parts[1]) ?? 0,
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context:     context,
      initialDate: _selectedDate,
      firstDate:   DateTime.now(),
      lastDate:    DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) => Theme(
        data: AppTheme.isDark(context) ? AppTheme.dark : AppTheme.light,
        child: child!,
      ),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context:     context,
      initialTime: isStart ? _startTime : _endTime,
      builder: (context, child) => Theme(
        data: AppTheme.isDark(context) ? AppTheme.dark : AppTheme.light,
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startTime = picked;
        } else {
          _endTime   = picked;
        }
      });
    }
  }

  Future<void> _handleSave() async {
    // Mark attribute rows so errors become visible
    setState(() => _showAttributeErrors = true);

    if (!_formKey.currentState!.validate()) return;

    // Validate that all three attributes have been chosen
    if (_formality.isEmpty || _activityLevel.isEmpty || _environment.isEmpty) {
      return;
    }

    // Validate end time is after start time
    if (_toMinutes(_endTime) <= _toMinutes(_startTime)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('End time must be after start time.'),
        backgroundColor: Colors.red,
      ));
      return;
    }

    // Validate no overlap with an existing event on the same day
    final conflict = _findOverlappingEvent();
    if (conflict != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          '"${conflict.title}" is already scheduled from '
          '${conflict.startTime} to ${conflict.endTime}. '
          'Please choose a different time.',
        ),
        backgroundColor: Colors.red.shade700,
        duration: const Duration(seconds: 4),
      ));
      return;
    }

    setState(() => _isLoading = true);
    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;

    // ── Create or update EventModel ──
    final event = EventModel(
      id:            _isEditing ? widget.event!.id : AppStateProvider.generateId(),
      title:         _titleController.text.trim(),
      date:          _selectedDate,
      startTime:     _formatTime(_startTime),
      endTime:       _formatTime(_endTime),
      formality:     _formality,
      activityLevel: _activityLevel,
      environment:   _environment,
      dressCode:     '',
      // Preserve confirmed outfit so editing an event never wipes it
      confirmedOutfitIds: _isEditing
          ? (widget.event!.confirmedOutfitIds)
          : const [],
    );

    // ── Save or update in provider (syncs to backend) ──
    final provider = context.read<AppStateProvider>();
    if (_isEditing) {
      await provider.updateEvent(event);
    } else {
      await provider.addEvent(event);
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_isEditing
            ? '"${event.title}" updated!'
            : '"${event.title}" added to your calendar!'),
        backgroundColor: AppColors.success,
      ),
    );
    AppRoutes.pop(context);
  }

  String _formatTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  /// Converts a [TimeOfDay] to total minutes from midnight for easy comparison.
  int _toMinutes(TimeOfDay t) => t.hour * 60 + t.minute;

  /// Returns the first event on [_selectedDate] whose time window overlaps with
  /// [_startTime]–[_endTime], or null if no conflict exists.
  /// When editing, the event itself is excluded from the check.
  EventModel? _findOverlappingEvent() {
    final newStart = _toMinutes(_startTime);
    final newEnd   = _toMinutes(_endTime);

    final sameDay = context.read<AppStateProvider>().eventsForDate(_selectedDate);
    for (final e in sameDay) {
      if (_isEditing && e.id == widget.event!.id) continue; // skip self
      final eStart = _toMinutes(_parseTime(e.startTime));
      final eEnd   = _toMinutes(_parseTime(e.endTime));
      // Overlap: ranges intersect; touching at boundary is fine
      if (newStart < eEnd && newEnd > eStart) return e;
    }
    return null;
  }

  String _formatDate(DateTime d) {
    const m = ['Jan','Feb','Mar','Apr','May','Jun',
                'Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${m[d.month - 1]} ${d.day}, ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);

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
        child: Column(children: [
          _buildAppBar(isDark),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenHorizontal),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: AppSpacing.xl),

                    // AI hint / confirmed outfit preview
                    if (_isEditing && widget.event!.confirmedOutfitIds.isNotEmpty)
                      _buildConfirmedOutfitCard(isDark)
                    else
                      _buildAIBanner(isDark),
                    const SizedBox(height: AppSpacing.xxl),

                    // Title
                    _label('Event Title', isDark),
                    const SizedBox(height: AppSpacing.sm),
                    TextFormField(
                      controller: _titleController,
                      style: AppTextStyles.dark.bodyMedium.copyWith(
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: AppStrings.eventTitleHint,
                        prefixIcon: Icon(Icons.event_rounded,
                            color: isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lightTextMuted,
                            size: AppSizes.iconSm),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Please enter an event title';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: AppSpacing.xxl),

                    // Date & Time
                    _label('Date & Time', isDark),
                    const SizedBox(height: AppSpacing.sm),
                    Row(children: [
                      Expanded(
                        flex: 2,
                        child: _PickerField(
                          label:  _formatDate(_selectedDate),
                          icon:   Icons.calendar_today_rounded,
                          isDark: isDark,
                          onTap:  _pickDate,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: _PickerField(
                          label:  _formatTime(_startTime),
                          icon:   Icons.access_time_rounded,
                          isDark: isDark,
                          onTap:  () => _pickTime(isStart: true),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm),
                        child: Text('—',
                            style: AppTextStyles.dark.bodyMedium.copyWith(
                              color: isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lightTextMuted,
                            )),
                      ),
                      Expanded(
                        child: _PickerField(
                          label:  _formatTime(_endTime),
                          icon:   Icons.access_time_rounded,
                          isDark: isDark,
                          onTap:  () => _pickTime(isStart: false),
                        ),
                      ),
                    ]),

                    const SizedBox(height: AppSpacing.xxl),

                    // Attributes
                    _label('Event Attributes', isDark),
                    const SizedBox(height: AppSpacing.lg),
                    _buildAttributeRow('Formality',   _formalityOptions,   _formality,     isDark, (v) => setState(() { _formality     = v; _showAttributeErrors = false; }), _showAttributeErrors && _formality.isEmpty),
                    const SizedBox(height: AppSpacing.lg),
                    _buildAttributeRow('Activity',    _activityOptions,    _activityLevel, isDark, (v) => setState(() { _activityLevel = v; _showAttributeErrors = false; }), _showAttributeErrors && _activityLevel.isEmpty),
                    const SizedBox(height: AppSpacing.lg),
                    _buildAttributeRow('Environment', _environmentOptions, _environment,   isDark, (v) => setState(() { _environment   = v; _showAttributeErrors = false; }), _showAttributeErrors && _environment.isEmpty),

                    const SizedBox(height: AppSpacing.xxxl),

                    // Buttons
                    Row(children: [
                      Expanded(child: _cancelBtn(isDark)),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(child: _saveBtn()),
                    ]),

                    const SizedBox(height: AppSpacing.xxl),
                  ],
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _buildAppBar(bool isDark) {
    return Container(
      padding: EdgeInsets.only(
        top:    MediaQuery.of(context).padding.top + AppSpacing.sm,
        left:   AppSpacing.screenHorizontal,
        right:  AppSpacing.screenHorizontal,
        bottom: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkBackground : AppColors.lightBackground,
        border: Border(
          bottom: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: AppSizes.borderNormal,
          ),
        ),
      ),
      child: Row(children: [
        GestureDetector(
          onTap: () => AppRoutes.pop(context),
          child: Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkSurfaceElevated
                  : AppColors.lightSurfaceElevated,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
            ),
            child: Icon(Icons.arrow_back_rounded,
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
                size: AppSizes.iconSm),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_isEditing ? 'Edit Event' : AppStrings.addNewEvent,
              style: AppTextStyles.dark.titleMedium.copyWith(
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              )),
          Text(_isEditing ? 'Update your event details' : AppStrings.getAiOutfit,
              style: AppTextStyles.dark.caption.copyWith(
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted,
              )),
        ]),
      ]),
    );
  }

  Widget _buildConfirmedOutfitCard(bool isDark) {
    return Consumer<AppStateProvider>(
      builder: (ctx, ap, _) {
        final outfit      = ap.getEventOutfit(widget.event!.id);
        final shoeOptions = outfit != null
            ? (outfit['shoe_options'] as List? ?? []).cast<Map<String, dynamic>>()
            : <Map<String, dynamic>>[];
        final allItems    = outfit != null
            ? (outfit['items']       as List? ?? []).cast<Map<String, dynamic>>()
            : <Map<String, dynamic>>[];
        final hasLiveData = allItems.isNotEmpty;

        // Score: shoe-aware live score → outfit score → persisted event score
        final effectiveScore = shoeOptions.isNotEmpty
            ? (shoeOptions[_selectedShoeIndex.clamp(0, shoeOptions.length - 1)]
                    ['score'] as num?)
                ?.toDouble()
            : (outfit?['score'] as num?)?.toDouble()
                ?? widget.event!.confirmedOutfitScore;

        // Build live display items: non-shoe + selected shoe merged & sorted
        const kOrder = {
          'Tops': 0, 'Dresses': 1, 'Bottoms': 2, 'Shoes': 3, 'Jackets': 4,
        };
        final nonShoe = allItems
            .where((i) => (i['category'] as String?) != 'Shoes')
            .toList();
        Map<String, dynamic>? shoeItem;
        if (shoeOptions.isNotEmpty) {
          final s = shoeOptions[_selectedShoeIndex.clamp(0, shoeOptions.length - 1)];
          shoeItem = {
            'id': s['id'] ?? '', 'category': 'Shoes',
            'name': s['name'] ?? '', 'color': s['color'] ?? '',
            'image_url': s['image_url'] ?? '',
          };
        } else {
          final m = allItems.where((i) => (i['category'] as String?) == 'Shoes');
          shoeItem = m.isEmpty ? null : m.first;
        }
        final liveItems = [...nonShoe, if (shoeItem != null) shoeItem]
          ..sort((a, b) =>
              (kOrder[a['category'] as String? ?? ''] ?? 5)
                  .compareTo(kOrder[b['category'] as String? ?? ''] ?? 5));

        // Fallback items from confirmedOutfitIds (when outfit not in cache)
        List fallbackItems = [];
        if (!hasLiveData) {
          fallbackItems = widget.event!.confirmedOutfitIds
              .map((id) => ap.getItemById(id))
              .where((item) => item != null)
              .toList()
            ..sort((a, b) {
              final oa = kOrder[a!.category] ?? 5;
              final ob = kOrder[b!.category] ?? 5;
              return oa.compareTo(ob);
            });
        }

        // Build a synthetic outfit map from fallback items so the detail sheet
        // can still be opened even when the live outfit is no longer in cache.
        final Map<String, dynamic>? fallbackOutfit =
            !hasLiveData && fallbackItems.isNotEmpty
                ? {
                    'items': fallbackItems.map((item) => {
                      'id':        item!.id,
                      'name':      item.name,
                      'category':  item.category,
                      'color':     item.color,
                      'image_url': item.imageUrl,
                    }).toList(),
                    'shoe_options': <Map<String, dynamic>>[],
                    'score': widget.event!.confirmedOutfitScore,
                  }
                : null;

        // The outfit to show in the detail sheet: live cache first, fallback second
        final outfitForSheet = outfit ?? fallbackOutfit;

        return Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.success.withOpacity(0.08),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.success.withOpacity(0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [

              // ── Header: checkmark | title + subtitle | score ──
              Row(children: [
                Container(
                  width: 36, height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.success.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: const Icon(Icons.check_circle_rounded,
                      color: AppColors.success, size: AppSizes.iconSm),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Your Chosen Outfit',
                          style: AppTextStyles.dark.labelLarge.copyWith(
                            color: AppColors.success,
                            fontWeight: FontWeight.w700,
                          )),
                      Text('Confirmed for this event',
                          style: AppTextStyles.dark.caption.copyWith(
                            color: isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lightTextMuted,
                          )),
                    ],
                  ),
                ),
                if (effectiveScore != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  _buildScoreBadge(effectiveScore),
                ],
              ]),

              const SizedBox(height: AppSpacing.md),

              // ── Items row (tap → full detail sheet) ────────────
              GestureDetector(
                onTap: outfitForSheet != null
                    ? () => EventOutfitDetailSheet.show(
                          context,
                          outfit:           outfitForSheet,
                          event:            widget.event!,
                          isDark:           isDark,
                          initialShoeIndex: _selectedShoeIndex,
                          onShoeSelected:   (idx) =>
                              setState(() => _selectedShoeIndex = idx),
                        )
                    : null,
                child: hasLiveData
                    ? SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(children: [
                          for (int i = 0; i < liveItems.length; i++) ...[
                            if (i > 0) const SizedBox(width: AppSpacing.sm),
                            _thumbFromMap(liveItems[i], 64),
                          ],
                        ]),
                      )
                    : fallbackItems.isNotEmpty
                        ? SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: fallbackItems.map((item) {
                                final catColor =
                                    CategoryStyle.colorOf(item!.category, item.subcategory);
                                final catIcon =
                                    CategoryStyle.iconOf(item.category, item.subcategory);
                                return Padding(
                                  padding: const EdgeInsets.only(
                                      right: AppSpacing.sm),
                                  child: Container(
                                    width: 64, height: 64,
                                    decoration: BoxDecoration(
                                      color: catColor.withOpacity(0.1),
                                      borderRadius:
                                          BorderRadius.circular(AppRadius.md),
                                      border: Border.all(
                                          color: catColor.withOpacity(0.3)),
                                    ),
                                    child: item.imageUrl.isNotEmpty
                                        ? ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                                AppRadius.md - 1),
                                            child: Image.network(item.imageUrl,
                                                width: 64, height: 64,
                                                fit: BoxFit.contain,
                                                errorBuilder: (_, __, ___) =>
                                                    Center(
                                                      child: Icon(catIcon,
                                                          color: catColor,
                                                          size:
                                                              AppSizes.iconMd),
                                                    )),
                                          )
                                        : Center(
                                            child: Icon(catIcon,
                                                color: catColor,
                                                size: AppSizes.iconMd)),
                                  ),
                                );
                              }).toList(),
                            ),
                          )
                        : const SizedBox.shrink(),
              ),

              // ── "Also works with" shoe alternatives ────────────
              if (shoeOptions.length > 1) ...[
                const SizedBox(height: AppSpacing.md),
                Row(children: [
                  Icon(Icons.directions_walk_outlined,
                      size: 12,
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted),
                  const SizedBox(width: 4),
                  Text('Also works with',
                      style: TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted,
                      )),
                  const Spacer(),
                  if (_selectedShoeIndex != 0)
                    GestureDetector(
                      onTap: () => setState(() => _selectedShoeIndex = 0),
                      child: const Row(children: [
                        Icon(Icons.refresh_rounded,
                            size: 11, color: AppColors.primaryBlue),
                        SizedBox(width: 3),
                        Text('Best',
                            style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w600,
                              color: AppColors.primaryBlue,
                            )),
                      ]),
                    ),
                ]),
                const SizedBox(height: AppSpacing.sm),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (int i = 1; i < shoeOptions.length; i++) ...[
                      if (i > 1) const SizedBox(width: AppSpacing.sm),
                      GestureDetector(
                        onTap: () => setState(() =>
                            _selectedShoeIndex =
                                (_selectedShoeIndex == i) ? 0 : i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.all(2.0),
                          decoration: BoxDecoration(
                            borderRadius:
                                BorderRadius.circular(AppRadius.md + 2),
                            border: Border.all(
                              color: _selectedShoeIndex == i
                                  ? AppColors.primaryBlue
                                  : Colors.transparent,
                              width: 2.0,
                            ),
                          ),
                          child: _thumbFromMap({
                            'category':  'Shoes',
                            'image_url': shoeOptions[i]['image_url'] ?? '',
                            'name':      shoeOptions[i]['name']      ?? '',
                          }, 52),
                        ),
                      ),
                    ],
                  ]),
                ),
              ],

              const SizedBox(height: AppSpacing.md),

              // ── Action buttons: Try On | Remove Outfit ─────────
              Row(children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => ap.switchToTab(3),
                    child: Container(
                      height: AppSizes.buttonHeightSm,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [
                          AppColors.primaryBlueBright,
                          AppColors.primaryBlueDark,
                        ]),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        boxShadow: [BoxShadow(
                          color: AppColors.primaryBlue.withOpacity(0.3),
                          blurRadius: 8, offset: const Offset(0, 3),
                        )],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.accessibility_new_rounded,
                              color: Colors.white, size: AppSizes.iconXs),
                          const SizedBox(width: AppSpacing.xs),
                          Text(AppStrings.tryOn,
                              style: AppTextStyles.dark.buttonSmall
                                  .copyWith(color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: GestureDetector(
                    onTap: () => _confirmRemoveOutfit(ap),
                    child: Container(
                      height: AppSizes.buttonHeightSm,
                      decoration: BoxDecoration(
                        color: AppColors.error.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(
                            color: AppColors.error.withOpacity(0.35)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.remove_circle_outline_rounded,
                              color: AppColors.error, size: AppSizes.iconXs),
                          const SizedBox(width: AppSpacing.xs),
                          Text('Remove Outfit',
                              style: AppTextStyles.dark.buttonSmall
                                  .copyWith(color: AppColors.error)),
                        ],
                      ),
                    ),
                  ),
                ),
              ]),
            ],
          ),
        );
      },
    );
  }

  // ── Map-based item thumbnail (matches home screen _thumb) ──
  Widget _thumbFromMap(Map<String, dynamic> item, double size) {
    final cat      = item['category']    as String? ?? '';
    final sub      = item['subcategory'] as String? ?? '';
    final imageUrl = (item['image_url'] ?? item['imageUrl'] ?? '') as String;
    final c  = CategoryStyle.colorOf(cat, sub);
    final ic = CategoryStyle.iconOf(cat, sub);
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(
        color: c.withOpacity(0.1),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: c.withOpacity(0.3)),
      ),
      child: imageUrl.isNotEmpty
          ? ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md - 1),
              child: Image.network(imageUrl,
                  width: size, height: size, fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) =>
                      Center(child: Icon(ic, color: c, size: size * 0.4))),
            )
          : Center(child: Icon(ic, color: c, size: size * 0.4)),
    );
  }

  // ── Confirm remove / undo outfit ──
  Future<void> _confirmRemoveOutfit(AppStateProvider ap) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Remove Outfit?'),
        content: const Text(
          'Your confirmed outfit will be unconfirmed and '
          'available for other events again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Remove',
                style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      final uid = ap.user?.uid;
      if (uid != null) await ap.clearEventOutfit(uid, widget.event!.id);
    }
  }

  /// AI score badge — matches the design used on the Home screen.
  Widget _buildScoreBadge(double score) {
    final s     = score.round();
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


  Widget _buildAIBanner(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.primaryBlue.withOpacity(0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.primaryBlue.withOpacity(0.25)),
      ),
      child: Row(children: [
        Expanded(
          child: Text(
            'Fill in your event details and our AI will recommend the perfect outfit!',
            style: AppTextStyles.dark.bodySmall.copyWith(
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
        ),
      ]),
    );
  }

  Widget _label(String text, bool isDark) => Text(
        text,
        style: AppTextStyles.dark.labelLarge.copyWith(
          color: isDark
              ? AppColors.darkTextSecondary
              : AppColors.lightTextSecondary,
        ),
      );

  Widget _buildAttributeRow(
    String label,
    List<String> options,
    String selected,
    bool isDark,
    ValueChanged<String> onSelect,
    bool showError,
  ) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(label,
            style: AppTextStyles.dark.bodySmall.copyWith(
              color: showError
                  ? AppColors.error
                  : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
            )),
        const SizedBox(width: AppSpacing.xs),
        Text('*',
            style: AppTextStyles.dark.bodySmall.copyWith(
              color: AppColors.error,
            )),
      ]),
      const SizedBox(height: AppSpacing.sm),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: options.map((option) {
            final isActive = selected == option;
            return Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: GestureDetector(
                onTap: () => onSelect(option),
                child: AnimatedContainer(
                  duration: AppDurations.fast,
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                  decoration: BoxDecoration(
                    gradient: isActive
                        ? const LinearGradient(colors: [
                            AppColors.primaryBlueBright,
                            AppColors.primaryBlueDark,
                          ])
                        : null,
                    color: isActive
                        ? null
                        : (isDark
                            ? AppColors.darkSurface
                            : AppColors.lightSurface),
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    border: Border.all(
                      color: isActive
                          ? AppColors.primaryBlue
                          : showError
                              ? AppColors.error.withOpacity(0.6)
                              : (isDark
                                  ? AppColors.darkBorder
                                  : AppColors.lightBorder),
                    ),
                    boxShadow: isActive
                        ? [BoxShadow(
                            color: AppColors.primaryBlue.withOpacity(0.3),
                            blurRadius: 8, offset: const Offset(0, 3))]
                        : null,
                  ),
                  child: Text(option,
                      style: AppTextStyles.dark.labelMedium.copyWith(
                        color: isActive
                            ? Colors.white
                            : (isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary),
                        fontWeight: isActive
                            ? FontWeight.w600
                            : FontWeight.w400,
                      )),
                ),
              ),
            );
          }).toList(),
        ),
      ),
      if (showError) ...[
        const SizedBox(height: AppSpacing.xs),
        Text('Please select a $label',
            style: AppTextStyles.dark.caption.copyWith(
              color: AppColors.error,
            )),
      ],
    ]);
  }

  Widget _cancelBtn(bool isDark) => GestureDetector(
        onTap: () => AppRoutes.pop(context),
        child: Container(
          height: AppSizes.buttonHeightMd,
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
            borderRadius: BorderRadius.circular(AppRadius.button),
            border: Border.all(
                color:
                    isDark ? AppColors.darkBorder : AppColors.lightBorder),
          ),
          child: Center(
            child: Text(AppStrings.cancel,
                style: AppTextStyles.dark.button.copyWith(
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                )),
          ),
        ),
      );

  Widget _saveBtn() => GestureDetector(
        onTap: _isLoading ? null : _handleSave,
        child: Container(
          height: AppSizes.buttonHeightMd,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.primaryBlueBright, AppColors.primaryBlueDark],
            ),
            borderRadius: BorderRadius.circular(AppRadius.button),
            boxShadow: [
              BoxShadow(
                color: AppColors.primaryBlue.withOpacity(0.4),
                blurRadius: 12, offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Center(
            child: _isLoading
                ? const SizedBox(
                    width: 22, height: 22,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2.5))
                : Text(_isEditing ? 'Update Event' : AppStrings.saveEvent,
                    style: AppTextStyles.dark.button
                        .copyWith(color: Colors.white)),
          ),
        ),
      );
}

// ─────────────────────────────────────────────
// 🗓️ PICKER FIELD
// ─────────────────────────────────────────────
class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.label, required this.icon,
    required this.isDark, required this.onTap,
  });
  final String label; final IconData icon;
  final bool isDark;  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: AppSizes.inputHeight,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkInputBackground
              : AppColors.lightInputBackground,
          borderRadius: BorderRadius.circular(AppRadius.input),
          border: Border.all(
            color: isDark
                ? AppColors.darkInputBorder
                : AppColors.lightInputBorder,
          ),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon,
              size: AppSizes.iconXs,
              color: isDark
                  ? AppColors.darkTextMuted
                  : AppColors.lightTextMuted),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(label,
                style: AppTextStyles.dark.bodySmall.copyWith(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                  fontWeight: FontWeight.w500,
                ),
                overflow: TextOverflow.ellipsis),
          ),
        ]),
      ),
    );
  }
}