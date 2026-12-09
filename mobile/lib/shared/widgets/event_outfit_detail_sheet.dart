import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:styleai/core/constants/app_colors.dart';
import 'package:styleai/core/constants/app_constants.dart';
import 'package:styleai/core/constants/app_text_styles.dart';
import 'package:styleai/core/routes/app_routes.dart';
import 'package:styleai/core/utils/category_style.dart';
import 'package:styleai/models/event_model.dart';
import 'package:styleai/models/outfit_model.dart';
import 'package:styleai/models/wardrobe_item_model.dart';
import 'package:styleai/providers/app_state_provider.dart';

/// Shared bottom-sheet widget that shows a full outfit detail view for a
/// specific event.  Used by both the Home screen event cards and the Edit
/// Event screen confirmed-outfit card.
///
/// Call [EventOutfitDetailSheet.show] as a convenience wrapper around
/// [showModalBottomSheet].

class EventOutfitDetailSheet extends StatefulWidget {
  const EventOutfitDetailSheet({
    super.key,
    required this.outfit,
    required this.event,
    required this.isDark,
    required this.initialShoeIndex,
    required this.onShoeSelected,
  });

  final Map<String, dynamic> outfit;
  final EventModel            event;
  final bool                  isDark;
  final int                   initialShoeIndex;
  final void Function(int)    onShoeSelected;

  /// Convenience method — opens the sheet and handles the [showModalBottomSheet]
  /// boilerplate.
  static void show(
    BuildContext context, {
    required Map<String, dynamic> outfit,
    required EventModel event,
    required bool isDark,
    required int initialShoeIndex,
    required void Function(int) onShoeSelected,
  }) {
    showModalBottomSheet(
      context:            context,
      isScrollControlled: true,
      useSafeArea:        true,
      backgroundColor:    Colors.transparent,
      builder: (_) => EventOutfitDetailSheet(
        outfit:           outfit,
        event:            event,
        isDark:           isDark,
        initialShoeIndex: initialShoeIndex,
        onShoeSelected:   onShoeSelected,
      ),
    );
  }

  @override
  State<EventOutfitDetailSheet> createState() => _EventOutfitDetailSheetState();
}

class _EventOutfitDetailSheetState extends State<EventOutfitDetailSheet> {
  late int _selectedShoeIndex;

  @override
  void initState() {
    super.initState();
    _selectedShoeIndex = widget.initialShoeIndex;
  }

  // ── Data accessors ──────────────────────────────────────────────────────────
  List<Map<String, dynamic>> get _allItems =>
      (widget.outfit['items'] as List? ?? []).cast<Map<String, dynamic>>();

  List<Map<String, dynamic>> get _shoeOptions =>
      (widget.outfit['shoe_options'] as List? ?? []).cast<Map<String, dynamic>>();

  double get _effectiveScore {
    final opts = _shoeOptions;
    if (opts.isEmpty) return (widget.outfit['score'] as num?)?.toDouble() ?? 0.0;
    final idx = _selectedShoeIndex.clamp(0, opts.length - 1);
    return (opts[idx]['score'] as num?)?.toDouble() ??
        (widget.outfit['score'] as num?)?.toDouble() ??
        0.0;
  }

  static const _styleNames = {
    'Casual':     'Casual Look',
    'Formal':     'Smart Look',
    'Sporty':     'Active Look',
    'Streetwear': 'Street Style',
    'Bohemian':   'Boho Look',
    'Minimalist': 'Minimal Look',
  };

  String get _style => widget.outfit['style'] as String? ?? 'Casual';

  String get _displayName {
    final s = _style;
    return _styleNames[s] ?? (s.isNotEmpty ? '$s Outfit' : widget.event.title);
  }

  // ── Category sort ───────────────────────────────────────────────────────────
  static const _kCategoryOrder = ['Tops', 'Bottoms', 'Shoes', 'Jackets'];
  static int _catRank(String cat) {
    final idx = _kCategoryOrder.indexOf(cat);
    return idx >= 0 ? idx : _kCategoryOrder.length;
  }

  List<Map<String, dynamic>> _sortItems(List<Map<String, dynamic>> items) =>
      [...items]..sort((a, b) => _catRank(a['category'] as String? ?? '')
          .compareTo(_catRank(b['category'] as String? ?? '')));

  // ── Build ───────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: widget.isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      // Cap at 90 % of screen height — content scrolls when it overflows
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,  // ← sheet hugs its content
          children: [
            _buildHeader(),
            _buildItemsList(),
            _buildShoeSelector(),
            _buildActions(),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // ── Header ──────────────────────────────────────────────────────────────────
  Widget _buildHeader() {
    final score      = _effectiveScore.round();
    final scoreColor = score >= 80
        ? AppColors.success
        : score >= 60 ? AppColors.warning : AppColors.error;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 36, height: 4,
              margin: const EdgeInsets.only(bottom: AppSpacing.lg),
              decoration: BoxDecoration(
                color: widget.isDark
                    ? AppColors.darkBorder
                    : AppColors.lightBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          // Name + score badge
          Row(children: [
            Expanded(
              child: Text(
                _displayName,
                style: AppTextStyles.dark.headlineSmall.copyWith(
                  color: widget.isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Container(
              width: 56, height: 56,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [scoreColor.withOpacity(0.9), scoreColor],
                ),
                borderRadius: BorderRadius.circular(AppRadius.md),
                boxShadow: [BoxShadow(
                  color: scoreColor.withOpacity(0.3),
                  blurRadius: 8, offset: const Offset(0, 3),
                )],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('$score',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 20,
                          fontWeight: FontWeight.w800)),
                  const Text('AI',
                      style: TextStyle(
                          color: Colors.white70, fontSize: 10,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ]),
          const SizedBox(height: AppSpacing.sm),
          Row(children: [
            _styleChip(_style),
            const SizedBox(width: AppSpacing.sm),
            _infoChip('${_allItems.length} items'),
          ]),
        ],
      ),
    );
  }

  // ── Items list ──────────────────────────────────────────────────────────────
  Widget _buildItemsList() {
    final opts    = _shoeOptions;
    final nonShoe = _allItems
        .where((i) => (i['category'] as String?) != 'Shoes')
        .toList();

    Map<String, dynamic>? shoeItem;
    if (opts.isNotEmpty) {
      final s = opts[_selectedShoeIndex.clamp(0, opts.length - 1)];
      shoeItem = {
        'id':        s['id']        ?? '',
        'category':  'Shoes',
        'name':      s['name']      ?? '',
        'color':     s['color']     ?? '',
        'image_url': s['image_url'] ?? '',
      };
    } else {
      final m = _allItems.where((i) => (i['category'] as String?) == 'Shoes');
      shoeItem = m.isEmpty ? null : m.first;
    }

    final displayItems = _sortItems([
      ...nonShoe,
      if (shoeItem != null) shoeItem,
    ]);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Outfit Items'),
          const SizedBox(height: AppSpacing.md),
          ...displayItems.map(_buildItemRow),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }

  Widget _buildItemRow(Map<String, dynamic> item) {
    final id       = item['id']       as String? ?? '';
    final cat      = item['category'] as String? ?? '';
    final name     = item['name']     as String? ?? '';
    final color    = item['color']    as String? ?? '';
    final imageUrl = (item['image_url'] ?? item['imageUrl'] ?? '') as String;

    // Look up the full WardrobeItemModel so we can use its subcategory for
    // accessories (e.g. Watch, Hat) instead of the generic 'Accessories' style.
    WardrobeItemModel? wardrobeItem;
    if (id.isNotEmpty) {
      final wardrobe = context.read<AppStateProvider>().wardrobe;
      try {
        wardrobeItem = wardrobe.firstWhere((w) => w.id == id);
      } catch (_) {
        wardrobeItem = null;
      }
    }

    final sub       = item['subcategory'] as String? ?? wardrobeItem?.subcategory ?? '';
    final tileColor = CategoryStyle.colorOf(cat, sub);
    final icon      = CategoryStyle.iconOf(cat, sub);

    final rowContent = Row(children: [
      Container(
        width: 72, height: 72,
        decoration: BoxDecoration(
          color:        tileColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border:       Border.all(color: tileColor.withOpacity(0.3)),
        ),
        child: imageUrl.isNotEmpty
            ? ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md - 1),
                child: Image.network(imageUrl,
                    width: 72, height: 72, fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) =>
                        Center(child: Icon(icon, color: tileColor, size: 28))),
              )
            : Center(child: Icon(icon, color: tileColor, size: 28)),
      ),
      const SizedBox(width: AppSpacing.md),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            name.isNotEmpty ? name : cat,
            style: TextStyle(
              fontSize: 14, fontWeight: FontWeight.w600,
              color: widget.isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            ),
            maxLines: 2, overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Row(children: [
            if (color.isNotEmpty) ...[
              Text(color,
                  style: TextStyle(
                    fontSize: 12,
                    color: widget.isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  )),
              Text(' · ',
                  style: TextStyle(
                      fontSize: 12,
                      color: widget.isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted)),
            ],
            Text(CategoryStyle.label(cat, sub),
                style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w500,
                  color: tileColor,
                )),
          ]),
        ]),
      ),
      // Chevron — only shown when the item exists in the wardrobe
      if (wardrobeItem != null)
        Icon(
          Icons.chevron_right_rounded,
          size: 20,
          color: widget.isDark
              ? AppColors.darkTextMuted
              : AppColors.lightTextMuted,
        ),
    ]);

    if (wardrobeItem == null) {
      // Item no longer in wardrobe — render as plain non-tappable row
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: rowContent,
      );
    }

    // Capture for closure
    final targetItem = wardrobeItem;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () => AppRoutes.push(
            context,
            AppRoutes.addClothing,
            arguments: targetItem,
          ),
          child: rowContent,
        ),
      ),
    );
  }

  // ── Shoe selector ───────────────────────────────────────────────────────────
  Widget _buildShoeSelector() {
    final opts = _shoeOptions;
    if (opts.length <= 1) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            _sectionTitle('Also works with'),
            const Spacer(),
            if (_selectedShoeIndex != 0)
              GestureDetector(
                onTap: () {
                  setState(() => _selectedShoeIndex = 0);
                  widget.onShoeSelected(0);
                },
                child: const Row(children: [
                  Icon(Icons.refresh_rounded,
                      size: 11, color: AppColors.primaryBlue),
                  SizedBox(width: 3),
                  Text('Best',
                      style: TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w600,
                          color: AppColors.primaryBlue)),
                ]),
              ),
          ]),
          const SizedBox(height: AppSpacing.md),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (int i = 1; i < opts.length; i++) ...[
                  if (i > 1) const SizedBox(width: AppSpacing.md),
                  GestureDetector(
                    onTap: () {
                      final newIdx = _selectedShoeIndex == i ? 0 : i;
                      setState(() => _selectedShoeIndex = newIdx);
                      widget.onShoeSelected(newIdx);
                    },
                    child: Column(children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.all(2.0),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadius.md + 2),
                          border: Border.all(
                            color: _selectedShoeIndex == i
                                ? AppColors.primaryBlue
                                : Colors.transparent,
                            width: 2.0,
                          ),
                        ),
                        child: _thumbFromMap(opts[i], 60),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        width: 72,
                        child: Column(children: [
                          Text(
                            opts[i]['name'] as String? ?? '',
                            style: TextStyle(
                              fontSize: 10, fontWeight: FontWeight.w500,
                              color: widget.isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.lightTextSecondary,
                            ),
                            maxLines: 2, overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                          if ((opts[i]['color'] as String? ?? '').isNotEmpty)
                            Text(
                              opts[i]['color'] as String,
                              style: TextStyle(
                                fontSize: 9,
                                color: widget.isDark
                                    ? AppColors.darkTextMuted
                                    : AppColors.lightTextMuted,
                              ),
                              maxLines: 1, overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                        ]),
                      ),
                    ]),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }

  // ── Action buttons ──────────────────────────────────────────────────────────
  Widget _buildActions() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Consumer<AppStateProvider>(
        builder: (ctx, ap, _) {
          final latestEvent = ap.events.firstWhere(
            (e) => e.id == widget.event.id,
            orElse: () => widget.event,
          );
          final confirmedIds = Set<String>.from(latestEvent.confirmedOutfitIds);

          // isEventConfirmed checks in-memory flags (valid for the current session).
          // confirmedIds.isNotEmpty covers cross-session persistence — if the event
          // already has saved outfit IDs, it's confirmed regardless of in-memory state.
          final baseConfirmed = ap.isEventConfirmed(widget.event.id) ||
              confirmedIds.isNotEmpty;

          final opts = _shoeOptions;
          String? currentShoeId;
          if (opts.isNotEmpty) {
            final si = _selectedShoeIndex.clamp(0, opts.length - 1);
            currentShoeId = opts[si]['id'] as String?;
          }
          final confirmed = baseConfirmed &&
              (currentShoeId == null ||
               confirmedIds.isEmpty ||
               confirmedIds.contains(currentShoeId));

          final btnColor = confirmed ? AppColors.success : AppColors.warning;

          return Column(children: [
            // Try On 3D
            GestureDetector(
              onTap: () {
                Navigator.of(ctx).pop();
                ap.switchToTab(3);
              },
              child: Container(
                height: AppSizes.buttonHeightSm,
                width:  double.infinity,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryButtonGradient,
                  borderRadius: BorderRadius.circular(AppRadius.button),
                  boxShadow: [BoxShadow(
                    color:      AppColors.primaryBlue.withOpacity(0.35),
                    blurRadius: 8, offset: const Offset(0, 3),
                  )],
                ),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.accessibility_new_rounded,
                      color: Colors.white, size: AppSizes.iconSm),
                  const SizedBox(width: AppSpacing.xs),
                  Text('Try On',
                      style: AppTextStyles.dark.buttonSmall.copyWith(
                          color: Colors.white, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),

            const SizedBox(height: AppSpacing.sm),

            // Save Outfit
            _buildSaveButton(ap),

            const SizedBox(height: AppSpacing.sm),

            // Confirm / Undo
            GestureDetector(
              onTap: () async {
                final uid = ap.user?.uid;
                if (uid == null) return;

                if (confirmed) {
                  final shouldUndo = await showDialog<bool>(
                    context: ctx,
                    builder: (_) => AlertDialog(
                      title: const Text('Undo Confirmation?'),
                      content: const Text(
                        'Your outfit will be unconfirmed and '
                        'available for other events again.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: Text('Undo',
                              style: TextStyle(color: AppColors.error)),
                        ),
                      ],
                    ),
                  );
                  if (shouldUndo == true && ctx.mounted) {
                    await ap.clearEventOutfit(uid, widget.event.id);
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  }
                } else {
                  final nonShoeIds = _allItems
                      .where((i) => (i['category'] as String?) != 'Shoes')
                      .map((i) => (i['id'] as String?) ?? '')
                      .where((id) => id.isNotEmpty)
                      .toList();

                  String? shoeId;
                  if (opts.isNotEmpty) {
                    final idx = _selectedShoeIndex.clamp(0, opts.length - 1);
                    shoeId = opts[idx]['id'] as String?;
                  } else {
                    shoeId = _allItems
                        .where((i) => (i['category'] as String?) == 'Shoes')
                        .map((i) => (i['id'] as String?) ?? '')
                        .where((id) => id.isNotEmpty)
                        .firstOrNull;
                  }

                  ap.logWornOutfit(uid, widget.event.id, [
                    ...nonShoeIds,
                    if (shoeId != null && shoeId.isNotEmpty) shoeId,
                  ]);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                }
              },
              child: Container(
                height: 40,
                width:  double.infinity,
                decoration: BoxDecoration(
                  color:        btnColor.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(
                      color: btnColor.withOpacity(confirmed ? 0.5 : 0.3)),
                ),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(
                    confirmed
                        ? Icons.check_circle_rounded
                        : Icons.checkroom_rounded,
                    size: 14, color: btnColor,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    confirmed ? 'Outfit Confirmed ✓' : "I'm wearing this",
                    style: AppTextStyles.dark.buttonSmall.copyWith(
                        color: btnColor),
                  ),
                ]),
              ),
            ),
          ]);
        },
      ),
    );
  }

  // ── Save button ─────────────────────────────────────────────────────────────

  Widget _buildSaveButton(AppStateProvider ap) {
    // Build itemIds: non-shoe items + the currently selected shoe
    final opts = _shoeOptions;
    final nonShoeIds = _allItems
        .where((i) => (i['category'] as String?) != 'Shoes')
        .map((i) => (i['id'] as String?) ?? '')
        .where((id) => id.isNotEmpty)
        .toList();

    String? shoeId;
    if (opts.isNotEmpty) {
      final idx = _selectedShoeIndex.clamp(0, opts.length - 1);
      shoeId = opts[idx]['id'] as String?;
    } else {
      shoeId = _allItems
          .where((i) => (i['category'] as String?) == 'Shoes')
          .map((i) => (i['id'] as String?) ?? '')
          .where((id) => id.isNotEmpty)
          .firstOrNull;
    }

    final itemIds = [
      ...nonShoeIds,
      if (shoeId != null && shoeId.isNotEmpty) shoeId,
    ];

    // Use the outfit's own ID if available; otherwise derive a stable ID
    // from the sorted item IDs so the same combination is never duplicated.
    final outfitId =
        ((widget.outfit['id'] as String?)?.isNotEmpty ?? false)
            ? widget.outfit['id'] as String
            : (itemIds..sort()).join('_');

    final alreadySaved = ap.getOutfitById(outfitId) != null;

    return GestureDetector(
      onTap: () {
        if (alreadySaved) {
          ap.removeOutfit(outfitId);
        } else {
          final style     = _style;
          final name      = _styleNames[style] ??
              (style.isNotEmpty ? '$style Outfit' : widget.event.title);
          final newOutfit = OutfitModel(
            id:         outfitId,
            name:       name,
            style:      style,
            itemIds:    itemIds,
            score:      _effectiveScore.round(),
            isSaved:    true,
            eventId:    widget.event.id,
            sourceType: OutfitSource.ai,
            createdAt:  DateTime.now(),
          );
          ap.addOutfit(newOutfit);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Outfit saved! View it in Saved Outfits.'),
            backgroundColor: AppColors.success,
            duration: Duration(seconds: 2),
          ));
        }
      },
      child: Container(
        height: AppSizes.buttonHeightSm,
        width:  double.infinity,
        decoration: BoxDecoration(
          gradient: alreadySaved
              ? null
              : const LinearGradient(
                  colors: [Color(0xFFEC4899), Color(0xFFBE185D)],
                  begin: Alignment.topLeft,
                  end:   Alignment.bottomRight,
                ),
          color: alreadySaved
              ? const Color(0xFFEC4899).withOpacity(0.12)
              : null,
          borderRadius: BorderRadius.circular(AppRadius.button),
          border: alreadySaved
              ? Border.all(color: const Color(0xFFEC4899).withOpacity(0.5))
              : null,
          boxShadow: alreadySaved
              ? null
              : [
                  BoxShadow(
                    color:      const Color(0xFFBE185D).withOpacity(0.35),
                    blurRadius: 8,
                    offset:     const Offset(0, 3),
                  ),
                ],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(
            Icons.favorite_rounded,
            size:  AppSizes.iconSm,
            color: alreadySaved ? const Color(0xFFEC4899) : Colors.white,
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            alreadySaved ? 'Saved Outfit' : 'Save Outfit',
            style: AppTextStyles.dark.buttonSmall.copyWith(
              color:      alreadySaved ? const Color(0xFFEC4899) : Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ]),
      ),
    );
  }

  // ── Helpers ─────────────────────────────────────────────────────────────────

  Widget _thumbFromMap(Map<String, dynamic> item, double size) {
    final cat      = item['category']    as String? ?? 'Shoes';
    final sub      = item['subcategory'] as String? ?? '';
    final imageUrl = (item['image_url'] ?? item['imageUrl'] ?? '') as String;
    final c  = CategoryStyle.colorOf(cat, sub);
    final ic = CategoryStyle.iconOf(cat, sub);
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
                      Center(child: Icon(ic, color: c, size: size * 0.4))),
            )
          : Center(child: Icon(ic, color: c, size: size * 0.4)),
    );
  }

  Widget _sectionTitle(String text) => Text(
        text,
        style: TextStyle(
          fontSize: 14, fontWeight: FontWeight.w700,
          color: widget.isDark
              ? AppColors.darkTextPrimary
              : AppColors.lightTextPrimary,
        ),
      );

  Widget _styleChip(String style) => Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: 4),
        decoration: BoxDecoration(
          color:        AppColors.primaryBlue.withOpacity(0.12),
          borderRadius: BorderRadius.circular(AppRadius.full),
          border:       Border.all(color: AppColors.primaryBlue.withOpacity(0.4)),
        ),
        child: Text(style,
            style: AppTextStyles.dark.badge
                .copyWith(color: AppColors.primaryBlue)),
      );

  Widget _infoChip(String label) {
    final color = widget.isDark
        ? AppColors.darkTextMuted
        : AppColors.lightTextMuted;
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md, vertical: 4),
      decoration: BoxDecoration(
        color:        color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(AppRadius.full),
        border:       Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(label,
          style: AppTextStyles.dark.badge.copyWith(color: color)),
    );
  }
}
