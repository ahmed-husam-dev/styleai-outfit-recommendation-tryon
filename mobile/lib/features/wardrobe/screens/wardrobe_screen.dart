import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:styleai/core/constants/app_colors.dart';
import 'package:styleai/core/constants/app_constants.dart';
import 'package:styleai/core/utils/category_style.dart';
import 'package:styleai/core/constants/app_text_styles.dart';
import 'package:styleai/core/routes/app_routes.dart';
import 'package:styleai/core/theme/app_theme.dart';
import 'package:styleai/models/wardrobe_item_model.dart';
import 'package:styleai/providers/app_state_provider.dart';
import 'package:styleai/services/api_service.dart';
import 'package:styleai/services/firestore_service.dart';

/// StyleAI — Wardrobe Screen
/// Reads real wardrobe items from AppStateProvider.

class WardrobeScreen extends StatefulWidget {
  const WardrobeScreen({super.key});

  @override
  State<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends State<WardrobeScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double>   _fadeAnim;
  String _selectedCategory = 'All';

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

  @override
  Widget build(BuildContext context) {
    final isDark    = AppTheme.isDark(context);
    // ── Read real wardrobe from provider ──
    final appState  = context.watch<AppStateProvider>();
    final allItems  = appState.wardrobe;
    final gender    = appState.user?.gender;
    final filtered  = _selectedCategory == 'All'
        ? allItems
        : allItems.where((i) => i.category == _selectedCategory).toList();

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // ── Header ──
            SliverToBoxAdapter(
              child: _buildHeader(isDark, allItems.length),
            ),

            // ── Category filters ──
            SliverToBoxAdapter(
              child: _buildCategoryFilters(isDark, allItems, gender),
            ),

            const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.lg)),

            // ── Grid or empty state ──
            filtered.isEmpty
                ? SliverToBoxAdapter(
                    child: _buildEmptyState(isDark))
                : SliverPadding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.screenHorizontal),
                    sliver: SliverGrid(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => GestureDetector(
                          onTap: () => AppRoutes.push(
                            context, AppRoutes.addClothing,
                            arguments: filtered[index],
                          ),
                          child: _WardrobeItemCard(
                            item:     filtered[index],
                            isDark:   isDark,
                            onDelete: () => _confirmDelete(
                                context, filtered[index]),
                          ),
                        ),
                        childCount: filtered.length,
                      ),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount:   2,
                        crossAxisSpacing: AppSpacing.md,
                        mainAxisSpacing:  AppSpacing.md,
                        childAspectRatio: 0.82,
                      ),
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
  Widget _buildHeader(bool isDark, int count) {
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
          if (Navigator.canPop(context)) ...[
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                width: 36, height: 36,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurfaceElevated,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
                child: Icon(Icons.arrow_back_rounded,
                    color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                    size: AppSizes.iconSm),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppStrings.myWardrobe,
                    style: AppTextStyles.dark.headlineSmall.copyWith(
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                    )),
                const SizedBox(height: AppSpacing.xs),
                // ── Shows REAL item count ──
                Text(
                  count == 0
                      ? 'Your wardrobe is empty'
                      : '$count ${AppStrings.itemsInCollection}',
                  style: AppTextStyles.dark.bodySmall.copyWith(
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => AppRoutes.push(context, AppRoutes.addClothing),
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md, vertical: AppSpacing.sm),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [
                  AppColors.primaryBlueBright,
                  AppColors.primaryBlueDark,
                ]),
                borderRadius: BorderRadius.circular(AppRadius.full),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryBlue.withOpacity(0.3),
                    blurRadius: 8, offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.dry_cleaning_outlined,
                    color: Colors.white, size: AppSizes.iconSm),
                const SizedBox(width: AppSpacing.xs),
                Text(AppStrings.addItem,
                    style: AppTextStyles.dark.buttonSmall
                        .copyWith(color: Colors.white)),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  // ── Category filters with real counts ──
  Widget _buildCategoryFilters(
      bool isDark, List<WardrobeItemModel> allItems, String? gender) {
    final categories = AppStrings.wardrobeCategoriesForGender(gender);
    return SizedBox(
      height: AppSizes.chipHeight + AppSpacing.md,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenHorizontal),
        itemCount: categories.length,
        separatorBuilder: (_, __) =>
            const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          final cat      = categories[index];
          final isActive = _selectedCategory == cat;
          // ── Real count per category ──
          final count    = cat == 'All'
              ? allItems.length
              : allItems.where((i) => i.category == cat).length;

          // "All" uses primary blue; every other category uses its own colour
          final chipColor = cat == 'All'
              ? AppColors.primaryBlue
              : CategoryStyle.color(cat);

          return GestureDetector(
            onTap: () => setState(() => _selectedCategory = cat),
            child: AnimatedContainer(
              duration: AppDurations.normal,
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
              decoration: BoxDecoration(
                color: isActive
                    ? chipColor
                    : (isDark ? AppColors.darkSurface : AppColors.lightSurface),
                borderRadius: BorderRadius.circular(AppRadius.full),
                border: Border.all(
                  color: isActive
                      ? chipColor
                      : chipColor.withOpacity(0.45),
                  width: isActive ? 1.5 : 1.0,
                ),
                boxShadow: isActive
                    ? [
                        BoxShadow(
                          color: chipColor.withOpacity(0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        )
                      ]
                    : null,
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(cat,
                    style: AppTextStyles.dark.labelMedium.copyWith(
                      color: isActive
                          ? Colors.white
                          : (isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary),
                      fontWeight:
                          isActive ? FontWeight.w600 : FontWeight.w400,
                    )),
                const SizedBox(width: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs, vertical: 1),
                  decoration: BoxDecoration(
                    color: isActive
                        ? Colors.white.withOpacity(0.25)
                        : chipColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                  child: Text('$count',
                      style: AppTextStyles.dark.labelSmall.copyWith(
                        color: isActive
                            ? Colors.white
                            : chipColor,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                      )),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }

  // ── Empty state ──
  Widget _buildEmptyState(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal,
          vertical: AppSpacing.huge),
      child: Center(
        child: Column(children: [
          Container(
            width: 72, height: 72,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkSurfaceElevated
                  : AppColors.lightSurfaceElevated,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.checkroom_outlined,
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted,
                size: AppSizes.iconXl),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            _selectedCategory == 'All'
                ? 'Your wardrobe is empty'
                : 'No items in $_selectedCategory',
            style: AppTextStyles.dark.titleSmall.copyWith(
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Tap + to add your first clothing item',
            textAlign: TextAlign.center,
            style: AppTextStyles.dark.bodySmall.copyWith(
              color: isDark
                  ? AppColors.darkTextMuted
                  : AppColors.lightTextMuted,
            ),
          ),
        ]),
      ),
    );
  }

  // ── Confirm delete ──
  void _confirmDelete(BuildContext context, WardrobeItemModel item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Item'),
        content: Text('Remove "${item.name}" from your wardrobe?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              // Capture userId before closing the dialog
              final userId = context.read<AppStateProvider>().user?.uid;

              Navigator.pop(ctx);

              // 1. Remove from local state immediately
              if (context.mounted) {
                context.read<AppStateProvider>().removeWardrobeItem(item.id);
              }

              // 2. Delete from Firestore so it doesn't reappear on restart
              if (userId != null && userId != 'guest') {
                try {
                  await FirestoreService.deleteWardrobeItem(userId, item.id);
                } catch (_) {}

                // 3. Also delete from backend (cleans up any backend-side records)
                try {
                  await ApiService.deleteWardrobeItem(
                    userId,
                    item.id,
                    imageUrl: item.imageUrl,
                  );
                } catch (_) {}
              }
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
// 👕 WARDROBE ITEM CARD
// ─────────────────────────────────────────────
class _WardrobeItemCard extends StatelessWidget {
  const _WardrobeItemCard({
    required this.item,
    required this.isDark,
    required this.onDelete,
  });

  final WardrobeItemModel item;
  final bool              isDark;
  final VoidCallback      onDelete;

  IconData get _icon => CategoryStyle.iconOf(item.category, item.subcategory);

  @override
  Widget build(BuildContext context) {
    final catColor = CategoryStyle.colorOf(item.category, item.subcategory);
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(AppRadius.wardrobeCard),
        border: Border.all(
          color: catColor.withOpacity(0.35),
          width: AppSizes.borderNormal,
        ),
        boxShadow: [
          BoxShadow(
            color: catColor.withOpacity(isDark ? 0.12 : 0.08),
            blurRadius: AppConstants.shadowBlurSm,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Image / Icon area ──
          Expanded(
            child: Stack(
              children: [
                // ── Item image (bg-removed) or fallback icon ──
                ClipRRect(
                  borderRadius: const BorderRadius.only(
                    topLeft:  Radius.circular(AppRadius.wardrobeCard),
                    topRight: Radius.circular(AppRadius.wardrobeCard),
                  ),
                  child: Container(
                    width:  double.infinity,
                    height: double.infinity,
                    color: catColor.withOpacity(0.08),
                    child: item.imageUrl.isNotEmpty
                        ? Image.network(
                            item.imageUrl,
                            fit: BoxFit.contain,
                            errorBuilder: (_, __, ___) =>
                                _buildFallbackIcon(isDark),
                          )
                        : _buildFallbackIcon(isDark),
                  ),
                ),

                // Color dot — top right (real RGB if available)
                if (item.color.isNotEmpty)
                  Positioned(
                    top: AppSpacing.sm, right: AppSpacing.sm,
                    child: Container(
                      width: 16, height: 16,
                      decoration: BoxDecoration(
                        color: item.hasColorRgb
                            ? item.displayColor
                            : _colorFromName(item.color),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDark
                              ? AppColors.darkBorder
                              : AppColors.lightBorder,
                          width: AppSizes.borderNormal,
                        ),
                      ),
                    ),
                  ),

                // Delete button — top left
                Positioned(
                  top: AppSpacing.xs, left: AppSpacing.xs,
                  child: GestureDetector(
                    onTap: onDelete,
                    child: Container(
                      width: 24, height: 24,
                      decoration: BoxDecoration(
                        color: AppColors.error.withOpacity(0.15),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.error.withOpacity(0.3),
                        ),
                      ),
                      child: const Icon(Icons.close_rounded,
                          color: AppColors.error, size: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Info area ──
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  style: AppTextStyles.dark.labelLarge.copyWith(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                    fontSize: 12,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.xs),
                Builder(builder: (_) {
                  final catColor = CategoryStyle.colorOf(item.category, item.subcategory);
                  return Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm, vertical: 1),
                    decoration: BoxDecoration(
                      color: catColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Text(
                      CategoryStyle.label(item.category, item.subcategory),
                      style: AppTextStyles.dark.labelSmall.copyWith(
                        color: catColor,
                        fontSize: 9,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Fallback icon when no image is available
  Widget _buildFallbackIcon(bool isDark) {
    final color = CategoryStyle.colorOf(item.category, item.subcategory);
    return Container(
      width: double.infinity,
      height: double.infinity,
      color: isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurfaceElevated,
      child: Center(
        child: ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            colors: [color.withOpacity(0.7), color],
            begin: Alignment.topLeft,
            end:   Alignment.bottomRight,
          ).createShader(bounds),
          child: Icon(_icon, size: AppSizes.iconXxl, color: Colors.white),
        ),
      ),
    );
  }

  // Simple color name → Color fallback (used when RGB is unavailable)
  Color _colorFromName(String name) {
    const map = {
      'Black': Color(0xFF212121), 'White':   Color(0xFFF5F5F5),
      'Navy':  Color(0xFF1A237E), 'Blue':    Color(0xFF1565C0),
      'Red':   Color(0xFFE53935), 'Green':   Color(0xFF388E3C),
      'Grey':  Color(0xFF757575), 'Brown':   Color(0xFF6D4C41),
      'Beige': Color(0xFFD7CCC8), 'Cream':   Color(0xFFFFF8E1),
      'Pink':  Color(0xFFF48FB1), 'Camel':   Color(0xFFC8A96E),
    };
    return map[name] ?? AppColors.primaryBlue;
  }
}