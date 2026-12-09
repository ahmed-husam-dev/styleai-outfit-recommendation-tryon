import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:styleai/core/constants/app_colors.dart';
import 'package:styleai/core/constants/app_constants.dart';
import 'package:styleai/core/routes/app_routes.dart';
import 'package:styleai/core/utils/category_style.dart';
import 'package:styleai/core/constants/app_text_styles.dart';
import 'package:styleai/core/theme/app_theme.dart';
import 'package:styleai/models/outfit_model.dart';
import 'package:styleai/models/wardrobe_item_model.dart';
import 'package:styleai/providers/app_state_provider.dart';

/// StyleAI — Saved Outfits Screen
/// Reads real saved outfits from AppStateProvider.

class SavedOutfitsScreen extends StatefulWidget {
  const SavedOutfitsScreen({super.key});

  @override
  State<SavedOutfitsScreen> createState() =>
      _SavedOutfitsScreenState();
}

class _SavedOutfitsScreenState extends State<SavedOutfitsScreen>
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

  void _openSavedOutfitDetail(
      BuildContext context, OutfitModel outfit, List<WardrobeItemModel> items) {
    final isDark = AppTheme.isDark(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SavedOutfitDetailSheet(
        outfit:  outfit,
        items:   items,
        isDark:  isDark,
        onTryOn: () {
          Navigator.of(context).pop();
          final ap = context.read<AppStateProvider>();
          ap.setTryOnOutfitId(outfit.id);
          ap.switchToTab(3);
          Navigator.of(context).pop();
        },
        onFav:    () => context.read<AppStateProvider>().toggleFavorite(outfit.id),
        onDelete: () {
          Navigator.of(context).pop();
          _confirmDelete(context, outfit);
        },
      ),
    );
  }

  void _confirmDelete(BuildContext context, OutfitModel outfit) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Outfit'),
        content: Text('Remove "${outfit.name}" from saved outfits?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              context.read<AppStateProvider>().removeOutfit(outfit.id);
            },
            child: const Text('Remove',
                style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark      = AppTheme.isDark(context);
    // ── Read real saved outfits ──
    final appState    = context.watch<AppStateProvider>();
    final outfits     = appState.savedOutfits;
    final favCount    = outfits.where((o) => o.isFavorite).length;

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
          _buildAppBar(isDark, outfits.length, favCount),
          Expanded(
            child: outfits.isEmpty
                ? _buildEmptyState(isDark)
                : ListView.separated(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.screenHorizontal,
                        vertical: AppSpacing.lg),
                    itemCount: outfits.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.itemGap),
                    itemBuilder: (context, index) {
                      final outfit = outfits[index];
                      // Get real item names from wardrobe
                      final items = appState
                          .getItemsByIds(outfit.itemIds);
                      return _SavedOutfitCard(
                        outfit:   outfit,
                        items:    items,
                        isDark:   isDark,
                        onTap:    () => _openSavedOutfitDetail(context, outfit, items),
                        onTryOn:  () {
                          final ap = context.read<AppStateProvider>();
                          ap.setTryOnOutfitId(outfit.id);
                          ap.switchToTab(3);
                          Navigator.of(context).pop();
                        },
                        onFav: () => context
                            .read<AppStateProvider>()
                            .toggleFavorite(outfit.id),
                        onDelete: () =>
                            _confirmDelete(context, outfit),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }

  Widget _buildAppBar(bool isDark, int count, int favCount) {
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
        if (Navigator.canPop(context)) ...[
          GestureDetector(
            onTap: () => Navigator.pop(context),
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
        ],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(AppStrings.savedOutfits,
                style: AppTextStyles.dark.titleMedium.copyWith(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                )),
            Text(
              count == 0
                  ? 'No outfits saved yet'
                  : '$count ${AppStrings.curatedLooks}',
              style: AppTextStyles.dark.caption.copyWith(
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted,
              ),
            ),
          ]),
        ),
        if (favCount > 0)
          Container(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md, vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [
                AppColors.primaryBlueBright,
                AppColors.primaryBlueDark,
              ]),
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.favorite_rounded,
                  color: Colors.white, size: 12),
              const SizedBox(width: AppSpacing.xs),
              Text('$favCount',
                  style: AppTextStyles.dark.labelSmall
                      .copyWith(color: Colors.white)),
            ]),
          ),
      ]),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    const pink = Color(0xFFEC4899);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // Icon
          Container(
            width: 88, height: 88,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  pink.withOpacity(0.2),
                  pink.withOpacity(0.08),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
              border: Border.all(color: pink.withOpacity(0.35), width: 1.5),
            ),
            child: Icon(Icons.favorite_rounded,
                color: pink.withOpacity(0.85), size: AppSizes.iconXl),
          ),
          const SizedBox(height: AppSpacing.lg),

          // Title
          Text(
            'No saved outfits yet',
            style: AppTextStyles.dark.titleSmall.copyWith(
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          // Subtitle
          Text(
            'Outfits you save will live here —\nready to try on anytime.',
            textAlign: TextAlign.center,
            style: AppTextStyles.dark.bodySmall.copyWith(
              color: isDark
                  ? AppColors.darkTextMuted
                  : AppColors.lightTextMuted,
              height: 1.5,
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),

          // Step hints
          _buildHint(isDark, Icons.explore_rounded,
              'Browse outfits in Discover', AppColors.primaryBlue),
          const SizedBox(height: AppSpacing.sm),
          _buildHint(isDark, Icons.favorite_rounded,
              'Tap Save on any outfit you like', pink),
          const SizedBox(height: AppSpacing.sm),
          _buildHint(isDark, Icons.accessibility_new_rounded,
              'Try them on in 3D anytime', AppColors.accentBlue),
        ]),
      ),
    );
  }

  Widget _buildHint(
      bool isDark, IconData icon, String label, Color color) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 28, height: 28,
        decoration: BoxDecoration(
          color: color.withOpacity(0.15),
          shape: BoxShape.circle,
          border: Border.all(color: color.withOpacity(0.4), width: 1),
        ),
        child: Icon(icon, color: color, size: 14),
      ),
      const SizedBox(width: AppSpacing.sm),
      Flexible(
        child: Text(label,
            style: AppTextStyles.dark.bodySmall.copyWith(
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            )),
      ),
    ]);
  }
}

// ─────────────────────────────────────────────
// 💾 SAVED OUTFIT CARD
// ─────────────────────────────────────────────

const _kSavedCategoryOrder = ['Tops', 'Bottoms', 'Dresses', 'Shoes', 'Jackets'];

int _savedCategoryRank(String category) {
  final idx = _kSavedCategoryOrder.indexOf(category);
  return idx >= 0 ? idx : _kSavedCategoryOrder.length;
}

List<WardrobeItemModel> _sortedWardrobeItems(List<WardrobeItemModel> items) =>
    [...items]..sort(
        (a, b) => _savedCategoryRank(a.category).compareTo(_savedCategoryRank(b.category)));

class _SavedOutfitCard extends StatelessWidget {
  const _SavedOutfitCard({
    required this.outfit,
    required this.items,
    required this.isDark,
    required this.onTap,
    required this.onTryOn,
    required this.onFav,
    required this.onDelete,
  });

  final OutfitModel             outfit;
  final List<WardrobeItemModel> items;
  final bool                    isDark;
  final VoidCallback            onTap;
  final VoidCallback            onTryOn;
  final VoidCallback            onFav;
  final VoidCallback            onDelete;

  Color get _styleColor {
    switch (outfit.style) {
      case 'Formal':     return const Color(0xFF5C6BC0);
      case 'Sporty':     return const Color(0xFF26A69A);
      case 'Streetwear': return const Color(0xFFEF5350);
      case 'Bohemian':   return const Color(0xFFAB47BC);
      case 'Minimalist': return const Color(0xFF78909C);
      default:           return AppColors.primaryBlue;
    }
  }

  @override
  Widget build(BuildContext context) {
    final styleColor  = _styleColor;
    final sortedItems = _sortedWardrobeItems(items);
    final score       = outfit.score;

    return Container(
      decoration: BoxDecoration(
        color:        isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border:       Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        boxShadow: [
          BoxShadow(
            color:      Colors.black.withOpacity(isDark ? 0.15 : 0.05),
            blurRadius: AppConstants.shadowBlurMd, offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // ── Tappable upper section: images + outfit info ──
          GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Image row + score badge
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _buildImagesRow(sortedItems)),
                      const SizedBox(width: AppSpacing.md),
                      if (score > 0) _buildScoreBadge(score),
                    ],
                  ),
                ),

                // Outfit info
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        outfit.name,
                        style: AppTextStyles.dark.titleSmall.copyWith(
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                          decoration: BoxDecoration(
                            color:        styleColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(AppRadius.full),
                            border:       Border.all(color: styleColor.withOpacity(0.3)),
                          ),
                          child: Text(outfit.style,
                              style: AppTextStyles.dark.badge
                                  .copyWith(color: styleColor)),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                          decoration: BoxDecoration(
                            color:        AppColors.primaryBlue.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(AppRadius.full),
                            border:       Border.all(
                                color: AppColors.primaryBlue.withOpacity(0.2)),
                          ),
                          child: Text('${sortedItems.length} items',
                              style: AppTextStyles.dark.badge.copyWith(
                                  color: isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.lightTextSecondary)),
                        ),
                      ]),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Divider(
            color:     isDark ? AppColors.darkDivider : AppColors.lightDivider,
            height: 1, thickness: 1,
          ),

          // ── Action row ──
          Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg, vertical: AppSpacing.md),
            child: Row(children: [
              // Try On — expanded
              Expanded(
                child: GestureDetector(
                  onTap: onTryOn,
                  child: Container(
                    height: AppSizes.buttonHeightSm,
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryButtonGradient,
                      borderRadius: BorderRadius.circular(AppRadius.button),
                      boxShadow: [
                        BoxShadow(
                          color:      AppColors.primaryBlue.withOpacity(0.35),
                          blurRadius: 8, offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.accessibility_new_rounded,
                            color: Colors.white, size: AppSizes.iconSm),
                        const SizedBox(width: AppSpacing.xs),
                        Text(AppStrings.tryOn3D,
                            style: AppTextStyles.dark.buttonSmall
                                .copyWith(color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(width: AppSpacing.sm),

              // Favourite toggle
              GestureDetector(
                onTap: onFav,
                child: Container(
                  width: AppSizes.buttonHeightSm,
                  height: AppSizes.buttonHeightSm,
                  decoration: BoxDecoration(
                    color: outfit.isFavorite
                        ? const Color(0xFFEC4899).withOpacity(0.12)
                        : (isDark
                            ? AppColors.darkSurfaceElevated
                            : AppColors.lightSurfaceElevated),
                    borderRadius: BorderRadius.circular(AppRadius.button),
                    border: Border.all(
                      color: outfit.isFavorite
                          ? const Color(0xFFEC4899).withOpacity(0.5)
                          : (isDark
                              ? AppColors.darkBorder
                              : AppColors.lightBorder),
                    ),
                  ),
                  child: Icon(
                    outfit.isFavorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_outline_rounded,
                    color: outfit.isFavorite
                        ? const Color(0xFFEC4899)
                        : (isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted),
                    size: AppSizes.iconSm,
                  ),
                ),
              ),

              const SizedBox(width: AppSpacing.sm),

              // Remove / unsave
              GestureDetector(
                onTap: onDelete,
                child: Container(
                  width:  AppSizes.buttonHeightSm,
                  height: AppSizes.buttonHeightSm,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurfaceElevated
                        : AppColors.lightSurfaceElevated,
                    borderRadius: BorderRadius.circular(AppRadius.button),
                    border: Border.all(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder),
                  ),
                  child: Icon(Icons.delete_outline_rounded,
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
                      size: AppSizes.iconSm),
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _buildImagesRow(List<WardrobeItemModel> sortedItems) {
    const thumbSize = 64.0;
    const spacing   = AppSpacing.sm;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (int i = 0; i < sortedItems.length; i++) ...[
            if (i > 0) const SizedBox(width: spacing),
            _WardrobeThumbnail(item: sortedItems[i], isDark: isDark, size: thumbSize),
          ],
        ],
      ),
    );
  }

  Widget _buildScoreBadge(int score) {
    final color = score >= 80
        ? AppColors.success
        : score >= 60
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
        Text('$score',
            style: const TextStyle(
                color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
        const Text('AI', style: TextStyle(
            color: Colors.white70, fontSize: 9, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

// ─────────────────────────────────────────────
// SAVED OUTFIT DETAIL SHEET
// ─────────────────────────────────────────────

class _SavedOutfitDetailSheet extends StatefulWidget {
  const _SavedOutfitDetailSheet({
    required this.outfit,
    required this.items,
    required this.isDark,
    required this.onTryOn,
    required this.onFav,
    required this.onDelete,
  });

  final OutfitModel             outfit;
  final List<WardrobeItemModel> items;
  final bool                    isDark;
  final VoidCallback            onTryOn;
  final VoidCallback            onFav;
  final VoidCallback            onDelete;

  @override
  State<_SavedOutfitDetailSheet> createState() =>
      _SavedOutfitDetailSheetState();
}

class _SavedOutfitDetailSheetState extends State<_SavedOutfitDetailSheet> {
  static const Map<String, List<String>> _occasions = {
    'Casual':     ['Everyday wear', 'Weekend', 'Coffee shop', 'Casual outing'],
    'Formal':     ['Office', 'Business meeting', 'Dinner out', 'Smart casual'],
    'Sporty':     ['Gym', 'Sports activity', 'Outdoor', 'Active day'],
    'Streetwear': ['City walk', 'Social event', 'Night out', 'Creative setting'],
    'Bohemian':   ['Festival', 'Weekend', 'Artsy venue', 'Casual outing'],
    'Minimalist': ['Office', 'Everyday wear', 'Gallery', 'Clean aesthetic'],
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: widget.isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(),
            _buildItemsList(),
            _buildOccasions(),
            _buildActions(),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // ── Header ────────────────────────────────────────────────────────────────
  Widget _buildHeader() {
    final score      = widget.outfit.score;
    final scoreColor = score >= 80
        ? AppColors.success
        : score >= 60 ? AppColors.warning : AppColors.error;
    Color styleColor;
    switch (widget.outfit.style) {
      case 'Formal':     styleColor = const Color(0xFF5C6BC0); break;
      case 'Sporty':     styleColor = const Color(0xFF26A69A); break;
      case 'Streetwear': styleColor = const Color(0xFFEF5350); break;
      case 'Bohemian':   styleColor = const Color(0xFFAB47BC); break;
      case 'Minimalist': styleColor = const Color(0xFF78909C); break;
      default:           styleColor = AppColors.primaryBlue;
    }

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
                color: widget.isDark ? AppColors.darkBorder : AppColors.lightBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          // Name + score badge
          Row(children: [
            Expanded(
              child: Text(
                widget.outfit.name,
                style: AppTextStyles.dark.headlineSmall.copyWith(
                  color: widget.isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (score > 0)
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
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('$score',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 20,
                          fontWeight: FontWeight.w800)),
                  const Text('AI',
                      style: TextStyle(
                          color: Colors.white70, fontSize: 10,
                          fontWeight: FontWeight.w600)),
                ]),
              ),
          ]),
          const SizedBox(height: AppSpacing.sm),
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md, vertical: AppSpacing.xs),
              decoration: BoxDecoration(
                color:        styleColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(AppRadius.full),
                border:       Border.all(color: styleColor.withOpacity(0.3)),
              ),
              child: Text(widget.outfit.style,
                  style: AppTextStyles.dark.badge.copyWith(color: styleColor)),
            ),
            const SizedBox(width: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md, vertical: AppSpacing.xs),
              decoration: BoxDecoration(
                color:        AppColors.primaryBlue.withOpacity(0.08),
                borderRadius: BorderRadius.circular(AppRadius.full),
                border:       Border.all(color: AppColors.primaryBlue.withOpacity(0.2)),
              ),
              child: Text('${widget.items.length} items',
                  style: AppTextStyles.dark.badge.copyWith(
                      color: widget.isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary)),
            ),
          ]),
        ],
      ),
    );
  }

  // ── Items list ────────────────────────────────────────────────────────────
  Widget _buildItemsList() {
    final sorted = _sortedWardrobeItems(widget.items);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Outfit Items',
              style: AppTextStyles.dark.titleSmall.copyWith(
                color: widget.isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
                fontWeight: FontWeight.w700,
              )),
          const SizedBox(height: AppSpacing.md),
          ...sorted.map(_buildItemRow),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }

  Widget _buildItemRow(WardrobeItemModel item) {
    final tileColor = CategoryStyle.colorOf(item.category, item.subcategory);
    final icon      = CategoryStyle.iconOf(item.category, item.subcategory);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => AppRoutes.push(context, AppRoutes.addClothing,
            arguments: item),
        child: Row(children: [
          // Thumbnail
          Container(
            width: 72, height: 72,
            decoration: BoxDecoration(
              color:        tileColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border:       Border.all(color: tileColor.withOpacity(0.3)),
            ),
            child: item.imageUrl.isNotEmpty
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.md - 1),
                    child: Image.network(
                      item.imageUrl,
                      width: 72, height: 72, fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) =>
                          Center(child: Icon(icon, color: tileColor, size: 28)),
                    ),
                  )
                : Center(child: Icon(icon, color: tileColor, size: 28)),
          ),
          const SizedBox(width: AppSpacing.md),
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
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
                  if (item.color.isNotEmpty) ...[
                    Text(item.color,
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
                  Text(CategoryStyle.label(item.category, item.subcategory),
                      style: TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w500,
                        color: tileColor,
                      )),
                ]),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded,
              color: widget.isDark
                  ? AppColors.darkTextMuted
                  : AppColors.lightTextMuted,
              size: AppSizes.iconSm),
        ]),
      ),
    );
  }

  // ── Perfect for ───────────────────────────────────────────────────────────
  Widget _buildOccasions() {
    final occasions = _occasions[widget.outfit.style] ?? _occasions['Casual']!;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Perfect for',
              style: AppTextStyles.dark.titleSmall.copyWith(
                color: widget.isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
                fontWeight: FontWeight.w700,
              )),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm, runSpacing: AppSpacing.sm,
            children: occasions.map(_occasionChip).toList(),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }

  Widget _occasionChip(String label) => Container(
    padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md, vertical: AppSpacing.sm),
    decoration: BoxDecoration(
      color: widget.isDark
          ? AppColors.darkSurfaceElevated
          : AppColors.lightSurfaceElevated,
      borderRadius: BorderRadius.circular(AppRadius.full),
      border: Border.all(
          color: widget.isDark ? AppColors.darkBorder : AppColors.lightBorder),
    ),
    child: Text(label,
        style: TextStyle(
          fontSize: 12,
          color: widget.isDark
              ? AppColors.darkTextSecondary
              : AppColors.lightTextSecondary,
        )),
  );

  // ── Actions ───────────────────────────────────────────────────────────────
  Widget _buildActions() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        children: [
          // Try On — full width blue
          GestureDetector(
            onTap: widget.onTryOn,
            child: Container(
              height: AppSizes.buttonHeightSm,
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: AppColors.primaryButtonGradient,
                borderRadius: BorderRadius.circular(AppRadius.button),
                boxShadow: [BoxShadow(
                  color: AppColors.primaryBlue.withOpacity(0.35),
                  blurRadius: 8, offset: const Offset(0, 3),
                )],
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.accessibility_new_rounded,
                    color: Colors.white, size: AppSizes.iconSm),
                const SizedBox(width: AppSpacing.xs),
                Text(AppStrings.tryOn3D,
                    style: AppTextStyles.dark.buttonSmall.copyWith(
                        color: Colors.white, fontWeight: FontWeight.w600)),
              ]),
            ),
          ),

          const SizedBox(height: AppSpacing.sm),

          // Favourite + Delete row
          Row(children: [
            // Favourite toggle — expanded
            Expanded(
              child: GestureDetector(
                onTap: () {
                  widget.onFav();
                  setState(() {});
                },
                child: Container(
                  height: AppSizes.buttonHeightSm,
                  decoration: BoxDecoration(
                    color: widget.outfit.isFavorite
                        ? const Color(0xFFEC4899).withOpacity(0.12)
                        : (widget.isDark
                            ? AppColors.darkSurfaceElevated
                            : AppColors.lightSurfaceElevated),
                    borderRadius: BorderRadius.circular(AppRadius.button),
                    border: Border.all(
                      color: widget.outfit.isFavorite
                          ? const Color(0xFFEC4899).withOpacity(0.5)
                          : (widget.isDark
                              ? AppColors.darkBorder
                              : AppColors.lightBorder),
                    ),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(
                      widget.outfit.isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_outline_rounded,
                      color: widget.outfit.isFavorite
                          ? const Color(0xFFEC4899)
                          : (widget.isDark
                              ? AppColors.darkTextMuted
                              : AppColors.lightTextMuted),
                      size: AppSizes.iconSm,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      widget.outfit.isFavorite ? 'Unfavourite' : 'Favourite',
                      style: AppTextStyles.dark.buttonSmall.copyWith(
                        color: widget.outfit.isFavorite
                            ? const Color(0xFFEC4899)
                            : (widget.isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lightTextMuted),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ]),
                ),
              ),
            ),

            const SizedBox(width: AppSpacing.sm),

            // Delete
            GestureDetector(
              onTap: widget.onDelete,
              child: Container(
                height: AppSizes.buttonHeightSm,
                width:  AppSizes.buttonHeightSm,
                decoration: BoxDecoration(
                  color: widget.isDark
                      ? AppColors.darkSurfaceElevated
                      : AppColors.lightSurfaceElevated,
                  borderRadius: BorderRadius.circular(AppRadius.button),
                  border: Border.all(
                      color: widget.isDark
                          ? AppColors.darkBorder
                          : AppColors.lightBorder),
                ),
                child: Icon(Icons.delete_outline_rounded,
                    color: widget.isDark
                        ? AppColors.darkTextMuted
                        : AppColors.lightTextMuted,
                    size: AppSizes.iconSm),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// WARDROBE ITEM THUMBNAIL
// ─────────────────────────────────────────────
class _WardrobeThumbnail extends StatelessWidget {
  const _WardrobeThumbnail({
    required this.item,
    required this.isDark,
    this.size = 64,
  });
  final WardrobeItemModel item;
  final bool              isDark;
  final double            size;

  IconData get _icon  => CategoryStyle.iconOf(item.category, item.subcategory);
  Color    get _color => CategoryStyle.colorOf(item.category, item.subcategory);

  @override
  Widget build(BuildContext context) {
    final c = _color;
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(
        color:        c.withOpacity(0.1),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border:       Border.all(color: c.withOpacity(0.3)),
      ),
      child: item.imageUrl.isNotEmpty
          ? ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md - 1),
              child: Image.network(
                item.imageUrl,
                width: size, height: size, fit: BoxFit.contain,
                errorBuilder: (_, __, ___) =>
                    Center(child: Icon(_icon, color: c, size: AppSizes.iconMd)),
              ),
            )
          : Center(child: Icon(_icon, color: c, size: AppSizes.iconMd)),
    );
  }
}