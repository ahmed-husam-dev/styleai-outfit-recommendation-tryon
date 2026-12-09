// ignore_for_file: unused_element

import 'dart:math' show max;
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:styleai/core/constants/app_colors.dart';
import 'package:styleai/core/constants/app_constants.dart';
import 'package:styleai/core/utils/category_style.dart';
import 'package:styleai/core/constants/app_text_styles.dart';
import 'package:styleai/core/routes/app_routes.dart';
import 'package:styleai/core/theme/app_theme.dart';
import 'package:styleai/services/api_service.dart';
import 'package:styleai/models/event_model.dart';
import 'package:styleai/models/outfit_model.dart';
import 'package:styleai/models/wardrobe_item_model.dart';
import 'package:styleai/providers/app_state_provider.dart';

/// StyleAI — Virtual Try-On Screen
/// Tab 1 — AI Outfits: shows real outfits from provider.outfits
/// Tab 2 — Custom Outfit: shows real items from provider.wardrobe

class TryOnScreen extends StatefulWidget {
  const TryOnScreen({super.key});

  @override
  State<TryOnScreen> createState() => _TryOnScreenState();
}

class _TryOnScreenState extends State<TryOnScreen>
    with TickerProviderStateMixin {
  late TabController       _tabController;
  late AnimationController _fadeController;
  late Animation<double>   _fadeAnim;

  // Scroll controllers — used to jump back to the result image after try-on
  final ScrollController _aiScrollController     = ScrollController();
  final ScrollController _customScrollController = ScrollController();

  // AI tab state
  OutfitModel? _selectedOutfit;
  String?      _lastPreviewId;   // tracks last-seen preview so we clear on new one
  bool         _isSaving = false;

  // Custom tab state — keyed by slot (category or acc_subcategory)
  final Map<String, String> _aiSelectedItems     = {};
  final Map<String, String> _customSelectedItems = {};

  // Returns the active tab's map — safe for all reads/writes that happen
  // during user interaction (the user is always on the correct tab when tapping).
  Map<String, String> get _selectedItems =>
      _tabController.index == 0 ? _aiSelectedItems : _customSelectedItems;
  int?   _customScore;
  String _customFeedback = '';
  String _customStyle    = '';
  bool   _isRating       = false;
  String? _savedCustomOutfitId; // ID of the outfit saved in this session (null = not saved yet)

  // ── Inline outfit selection panel (Today's Outfits + Saved Outfits) ─────────
  EventModel?              _panelEvent;    // set when opened from a Today's event card
  OutfitModel?             _panelOutfit;   // set when opened from Saved Outfits / Discover
  List<WardrobeItemModel>  _panelItems  = [];
  Map<String, String>      _panelSelected = {};
  bool                     _isPanelSaving = false;
  bool                     _panelEventSaved = false;   // true after event-panel outfit is saved
  String?                  _panelEventSavedId;          // ID of the outfit saved from event panel

  // ── IDM-VTON Try-On state (per-tab so AI and Custom results are independent) ─
  String?                    _aiTryOnResultUrl;       // Result for AI Outfits tab
  List<Map<String, dynamic>> _aiCardItems = [];
  String?                    _customTryOnResultUrl;   // Result for Custom Outfit tab
  List<Map<String, dynamic>> _customCardItems = [];
  bool _aiIsApplyingTryOn     = false;   // per-tab loading flag
  bool _customIsApplyingTryOn = false;
  // Getter/setter route by active tab — safe for interaction-time only
  // (handleOutfitTryOn is always triggered while the user is on that tab).
  // Never use the getter inside build methods — use the per-tab fields directly.
  bool get _isApplyingTryOn => _tabController.index == 0
      ? _aiIsApplyingTryOn
      : _customIsApplyingTryOn;
  set _isApplyingTryOn(bool v) {
    if (_tabController.index == 0) {
      _aiIsApplyingTryOn = v;
    } else {
      _customIsApplyingTryOn = v;
    }
  }

  // ── Write helpers — always called while the triggering tab is active ──────
  set _tryOnResultUrl(String? v) {
    if (_tabController.index == 0) {
      _aiTryOnResultUrl = v;
    } else {
      _customTryOnResultUrl = v;
    }
  }

  set _cardItems(List<Map<String, dynamic>> v) {
    if (_tabController.index == 0) {
      _aiCardItems = v;
    } else {
      _customCardItems = v;
    }
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);

    _fadeController = AnimationController(
        vsync: this, duration: AppDurations.slow);
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: _fadeController, curve: Curves.easeOut));
    _fadeController.forward();

    // Nothing to pre-load — IDM-VTON runs on demand
  }

  @override
  void dispose() {
    _tabController.dispose();
    _fadeController.dispose();
    _aiScrollController.dispose();
    _customScrollController.dispose();
    super.dispose();
  }

  // ── Toggle save / unsave for the current AI outfit ──
  bool _isSavingScreenshot = false;

  Future<void> _handleScreenshot() async {
    final url = _tabController.index == 0 ? _aiTryOnResultUrl : _customTryOnResultUrl;
    if (url == null || url.isEmpty) return;
    if (_isSavingScreenshot) return;

    setState(() => _isSavingScreenshot = true);
    try {
      final hasAccess = await Gal.requestAccess();
      if (!hasAccess) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Photo library access denied')),
          );
        }
        return;
      }
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        await Gal.putImageBytes(response.bodyBytes);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Saved to your photo library'),
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save image: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingScreenshot = false);
    }
  }

  Future<void> _handleSaveAIOutfit(OutfitModel outfit) async {
    setState(() => _isSaving = true);
    await Future.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;

    final appState = context.read<AppStateProvider>();

    if (outfit.isSaved) {
      // ── Unsave ──
      // Pick the next outfit to display BEFORE removing
      final savedList = appState.outfits;
      final idx       = savedList.indexWhere((o) => o.id == outfit.id);
      OutfitModel? nextOutfit;
      if (savedList.length > 1) {
        // prefer the outfit after; fall back to the one before
        nextOutfit = idx < savedList.length - 1
            ? savedList[idx + 1]
            : savedList[idx - 1];
      }

      appState.removeOutfit(outfit.id);

      setState(() {
        _isSaving      = false;
        _selectedOutfit = nextOutfit; // null → auto-select first available
      });

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('"${outfit.name}" removed from saved outfits.'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ));
      return; // skip the generic setState at the bottom
    } else {
      // ── Save ──
      appState.addOutfit(outfit.copyWith(isSaved: true));
      // If this was a preview outfit, clear the preview flag
      if (appState.previewOutfit?.id == outfit.id) {
        appState.clearPreviewOutfit();
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('"${outfit.name}" saved to your outfits! ✨'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ));
    }

    setState(() => _isSaving = false);
  }

  // ── Save custom outfit built from wardrobe ──
  Future<void> _handleSaveCustomOutfit(
      List<WardrobeItemModel> selectedItems) async {
    if (selectedItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one item first')),
      );
      return;
    }

    // Require minimum categories before saving
    final hasTop    = _customSelectedItems.containsKey('Tops');
    final hasJacket = _customSelectedItems.containsKey('Jackets');
    final hasBottom = _customSelectedItems.containsKey('Bottoms');
    final hasShoes  = _customSelectedItems.containsKey('Shoes');
    final hasDress  = _customSelectedItems.containsKey('Dresses');
    // Dress + Shoes is valid (dress covers top + bottom)
    final validCombo = hasDress ? hasShoes : ((hasTop || hasJacket) && hasBottom && hasShoes);
    if (!validCombo) {
      final missing = <String>[];
      if (hasDress) {
        if (!hasShoes) missing.add('Shoes');
      } else {
        if (!hasTop && !hasJacket) missing.add('a Top or Jacket');
        if (!hasBottom) missing.add('Bottoms');
        if (!hasShoes)  missing.add('Shoes');
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Please add ${missing.join(' + ')} to save this outfit'),
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }

    // Prompt for outfit name
    final isDark = AppTheme.isDark(context);
    final nameController = TextEditingController(
      text: _customStyle.isNotEmpty ? _customStyle : '',
    );
    final confirmed = await showModalBottomSheet<bool>(
      context:            context,
      isScrollControlled: true,
      useSafeArea:        true,
      backgroundColor:    Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // drag handle
            Center(
              child: Container(
                width: 40, height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              'Name Your Outfit',
              style: AppTextStyles.dark.headlineSmall.copyWith(
                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Give this outfit a name so you can find it later.',
              textAlign: TextAlign.center,
              style: AppTextStyles.dark.caption.copyWith(
                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller:    nameController,
              autofocus:     true,
              textCapitalization: TextCapitalization.words,
              style: AppTextStyles.dark.bodyMedium.copyWith(
                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              ),
              decoration: InputDecoration(
                hintText:  'e.g. Casual Friday, Date Night…',
                hintStyle: AppTextStyles.dark.bodyMedium.copyWith(
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                ),
                filled:      true,
                fillColor:   isDark ? AppColors.darkBackground : AppColors.lightBackground,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  borderSide: BorderSide(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  borderSide: BorderSide(
                    color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  borderSide: const BorderSide(
                    color: Color(0xFFEC4899), width: 1.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => Navigator.pop(ctx, false),
                  child: Container(
                    height: AppSizes.buttonHeightMd,
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.darkBackground : AppColors.lightBackground,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      border: Border.all(
                        color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                      ),
                    ),
                    child: Center(
                      child: Text('Cancel',
                          style: AppTextStyles.dark.button.copyWith(
                            color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                          )),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: () => Navigator.pop(ctx, true),
                  child: Container(
                    height: AppSizes.buttonHeightMd,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFEC4899), Color(0xFFBE185D)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Center(
                      child: Text('Save Outfit',
                          style: AppTextStyles.dark.button
                              .copyWith(color: Colors.white)),
                    ),
                  ),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    final outfitName = nameController.text.trim().isNotEmpty
        ? nameController.text.trim()
        : (_customStyle.isNotEmpty ? _customStyle : 'My Custom Outfit');

    setState(() => _isSaving = true);

    // Auto-rate if not already rated
    if (_customScore == null) {
      try {
        final userId = context.read<AppStateProvider>().user?.uid;
        if (userId != null) {
          final result = await ApiService.rateCustomOutfit(
            userId: userId,
            items: selectedItems.map((i) => {
              'id':          i.id,
              'name':        i.name,
              'category':    i.category,
              'subcategory': i.subcategory,
              'color':       i.color,
              'style':       i.style,
            }).toList(),
          );
          if (mounted) {
            setState(() {
              _customScore    = (result['score'] as num?)?.toInt() ?? 0;
              _customStyle    = result['style']    as String? ?? _customStyle;
              _customFeedback = result['feedback'] as String? ?? '';
            });
          }
        }
      } catch (_) {
        // Rating failed — save with score 0 rather than blocking the save
      }
    }

    if (!mounted) return;

    final outfit = OutfitModel(
      id:         AppStateProvider.generateId(),
      name:       outfitName,
      style:      _customStyle.isNotEmpty ? _customStyle : 'Custom',
      score:      _customScore ?? 0,
      itemIds:    selectedItems.map((i) => i.id).toList(),
      isSaved:    true,
      sourceType: OutfitSource.custom,
      createdAt:  DateTime.now(),
    );

    context.read<AppStateProvider>().addOutfit(outfit);

    // Keep the selection visible — store the saved outfit's ID and stop spinner
    setState(() {
      _isSaving             = false;
      _savedCustomOutfitId  = outfit.id;
    });

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('"$outfitName" saved! ✨'),
      backgroundColor: AppColors.success,
    ));
  }

  /// Slot key: category for most items, acc_<subcategory> for accessories
  String _slotKey(WardrobeItemModel item) {
    if (item.category == 'Accessories') {
      final sub = item.subcategory.isNotEmpty ? item.subcategory : item.category;
      return 'acc_${sub.toLowerCase()}';
    }
    return item.category;
  }

  Future<void> _handleRateOutfit(List<WardrobeItemModel> selectedItems) async {
    if (selectedItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one item to rate')),
      );
      return;
    }

    // Require the same minimum categories as try-on
    final hasTop    = _customSelectedItems.containsKey('Tops');
    final hasJacket = _customSelectedItems.containsKey('Jackets');
    final hasBottom = _customSelectedItems.containsKey('Bottoms');
    final hasShoes  = _customSelectedItems.containsKey('Shoes');
    final hasDress  = _customSelectedItems.containsKey('Dresses');
    final validCombo = hasDress ? hasShoes : ((hasTop || hasJacket) && hasBottom && hasShoes);
    if (!validCombo) {
      final missing = <String>[];
      if (hasDress) {
        if (!hasShoes) missing.add('Shoes');
      } else {
        if (!hasTop && !hasJacket) missing.add('a Top or Jacket');
        if (!hasBottom) missing.add('Bottoms');
        if (!hasShoes)  missing.add('Shoes');
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Please add ${missing.join(' + ')} to rate this outfit'),
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }

    final userId = context.read<AppStateProvider>().user?.uid;
    if (userId == null) return;

    setState(() => _isRating = true);

    try {
      final result = await ApiService.rateCustomOutfit(
        userId: userId,
        items: selectedItems.map((i) => {
          'id':          i.id,
          'name':        i.name,
          'category':    i.category,
          'subcategory': i.subcategory,
          'color':       i.color,
          'style':       i.style,
        }).toList(),
      );

      setState(() {
        _customScore    = (result['score'] as num?)?.toInt() ?? 0;
        _customStyle    = result['style']    as String? ?? '';
        _customFeedback = result['feedback'] as String? ?? '';
        _isRating       = false;
      });
    } catch (e) {
      setState(() => _isRating = false);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('Could not rate outfit: ${(e is ApiException) ? e.message : e.toString()}'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
    }
  }

  // ── IDM-VTON outfit try-on ────────────────────────────────────────────────
  // ── Jacket / Top conflict picker ─────────────────────────────────────────
  // Called when both a Top and a Jacket are selected on the Custom tab.
  // Shows a bottom sheet so the user picks which upper-body item to try on;
  // the other is silently deselected, then the try-on proceeds automatically.
  Future<void> _showJacketTopPicker(List<WardrobeItemModel> wardrobe) async {
    final isDark    = AppTheme.isDark(context);
    final topItem   = wardrobe.firstWhere((w) => w.id == _customSelectedItems['Tops']!);
    final jackItem  = wardrobe.firstWhere((w) => w.id == _customSelectedItems['Jackets']!);

    String? chosen; // 'top' | 'jacket' | null (cancel)

    await showModalBottomSheet<void>(
      context:            context,
      isScrollControlled: true,
      useSafeArea:        true,
      backgroundColor:    Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // drag handle
          Center(
            child: Container(
              width: 40, height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // title
          Text(
            'Choose Upper Body',
            style: AppTextStyles.dark.headlineSmall.copyWith(
              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'You selected both a Top and a Jacket.\nPick the one you want to try on.',
            textAlign: TextAlign.center,
            style: AppTextStyles.dark.caption.copyWith(
              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            ),
          ),
          const SizedBox(height: 24),

          // two cards side by side
          Row(children: [
            Expanded(child: _buildPickerCard(topItem,  'Tops',    isDark, ctx, () { chosen = 'top';    Navigator.pop(ctx); })),
            const SizedBox(width: 12),
            Expanded(child: _buildPickerCard(jackItem, 'Jackets', isDark, ctx, () { chosen = 'jacket'; Navigator.pop(ctx); })),
          ]),
          const SizedBox(height: 16),

          // cancel
          GestureDetector(
            onTap: () { chosen = null; Navigator.pop(ctx); },
            child: Center(
              child: Text('Cancel',
                  style: AppTextStyles.dark.caption.copyWith(
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  )),
            ),
          ),
        ]),
      ),
    );

    if (chosen == null) return;
    // Don't mutate the selection — both items stay in the outfit.
    // Just tell _handleOutfitTryOn to skip the unchosen upper-body slot.
    final excludeKey = chosen == 'top' ? 'Jackets' : 'Tops';
    await _handleOutfitTryOn(excludeKey: excludeKey);
  }

  Widget _buildPickerCard(
    WardrobeItemModel item,
    String category,
    bool isDark,
    BuildContext ctx,
    VoidCallback onTap,
  ) {
    final color = CategoryStyle.color(category);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkBackground : AppColors.lightBackground,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: color.withOpacity(0.4)),
        ),
        child: Column(children: [
          // image
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
            child: AspectRatio(
              aspectRatio: 1,
              child: item.imageUrl.isNotEmpty
                  ? Image.network(item.imageUrl, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Icon(
                          CategoryStyle.icon(category), color: color, size: 40))
                  : Center(child: Icon(CategoryStyle.icon(category), color: color, size: 40)),
            ),
          ),
          // label
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(children: [
              Text(
                item.name.isNotEmpty ? item.name : category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTextStyles.dark.labelMedium.copyWith(
                  color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(category,
                    style: AppTextStyles.dark.caption.copyWith(color: color)),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [color, color.withOpacity(0.7)]),
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
                child: Text('Select',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.dark.button.copyWith(color: Colors.white, fontSize: 13)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
  // ─────────────────────────────────────────────────────────────────────────

  Future<void> _handleOutfitTryOn({String? excludeKey}) async {
    if (_isApplyingTryOn) return;

    final userId   = context.read<AppStateProvider>().user?.uid;
    if (userId == null) return;
    final wardrobe = context.read<AppStateProvider>().wardrobe;

    // ── Custom-tab validation (only when not already resolving a conflict) ───
    if (_tabController.index == 1 && excludeKey == null) {
      final hasTop    = _customSelectedItems.containsKey('Tops');
      final hasJacket = _customSelectedItems.containsKey('Jackets');
      final hasBottom = _customSelectedItems.containsKey('Bottoms');
      final hasShoes  = _customSelectedItems.containsKey('Shoes');

      // Require at least one upper body + bottoms + shoes, OR dress + shoes
      final hasDress  = _customSelectedItems.containsKey('Dresses');
      final validCombo = hasDress ? hasShoes : ((hasTop || hasJacket) && hasBottom && hasShoes);
      if (!validCombo) {
        final missing = <String>[];
        if (hasDress) {
          if (!hasShoes) missing.add('Shoes');
        } else {
          if (!hasTop && !hasJacket) missing.add('a Top or Jacket');
          if (!hasBottom) missing.add('Bottoms');
          if (!hasShoes)  missing.add('Shoes');
        }
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Please add ${missing.join(' + ')} to try on'),
          behavior: SnackBarBehavior.floating,
        ));
        return;
      }

      // If both Top and Jacket selected — let user pick which to try on
      if (hasTop && hasJacket) {
        await _showJacketTopPicker(wardrobe);
        return; // picker calls _handleOutfitTryOn(excludeKey:…) after resolving
      }
    }
    // ────────────────────────────────────────────────────────────────────────

    // Build items list — pass ALL available attributes so the backend can
    // construct a rich garment description for IDM-VTON (better results).
    // excludeKey: slot to skip (e.g. 'Tops' or 'Jackets' when resolving conflict)
    final selectedMap = _tabController.index == 0 ? _aiSelectedItems : _customSelectedItems;
    final items = <Map<String, String>>[];
    for (final entry in selectedMap.entries) {
      if (entry.key == excludeKey) continue;
      final itemId = entry.value;
      final matches = wardrobe.where((w) => w.id == itemId).toList();
      if (matches.isEmpty) continue;
      final item = matches.first;
      if (item.imageUrl.isNotEmpty) {
        items.add({
          'image_url':   item.imageUrl,
          'category':    item.category,
          'name':        item.name,
          'color':       item.color,
          'subcategory': item.subcategory,
          'style':       item.style,
          'description': item.description,
        });
      }
    }

    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one item with an image')),
      );
      return;
    }

    setState(() => _isApplyingTryOn = true);

    try {
      final result = await ApiService.applyOutfitTryOn(
        userId: userId,
        items:  items,
      );
      if (!mounted) return;

      final status    = result['status']     as String? ?? '';
      final resultUrl = result['result_url'] as String? ?? '';
      final rawCards  = result['card_items'] as List?   ?? [];
      final message   = result['message']    as String? ?? '';
      final engine    = result['engine']     as String? ?? '';
      final idmError  = result['idm_error']  as String? ?? '';

      setState(() {
        _isApplyingTryOn = false;
        if (status == 'success' && resultUrl.isNotEmpty) {
          _tryOnResultUrl = resultUrl;
          _cardItems = rawCards
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      });

      // Scroll back to the top so the result image is immediately visible
      if (status == 'success' && resultUrl.isNotEmpty) {
        final sc = _tabController.index == 0
            ? _aiScrollController
            : _customScrollController;
        if (sc.hasClients) {
          sc.animateTo(0,
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOut);
        }
      }

      if (status == 'success' && resultUrl.isNotEmpty) {
        if (!mounted) return;
        // Build snackbar text: show IDM-VTON failure reason when FASHN.ai is fallback
        String snackText;
        if (engine.isNotEmpty) {
          if (engine == 'FASHN.ai' && idmError.isNotEmpty) {
            // Truncate long errors to keep the snackbar readable
            final shortErr = idmError.length > 80 ? '${idmError.substring(0, 80)}…' : idmError;
            snackText = '⚠ Try-On powered by FASHN.ai\n(IDM-VTON failed: $shortErr)';
          } else {
            snackText = '✓ Try-On powered by $engine';
          }
        } else {
          snackText = '✓ Try-On complete';
        }
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text(snackText),
            backgroundColor: engine == 'FASHN.ai' && idmError.isNotEmpty
                ? Colors.orange.shade700
                : Colors.green.shade700,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 6),
          ));
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text(message.isNotEmpty ? message : 'Try-on failed. Please try again.'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ));
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isApplyingTryOn = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text('Error: ${(e is ApiException) ? e.message : e.toString()}'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
    }
  }

  // ── Show try-on result in a full-screen dialog ────────────────────────────
  // ignore: duplicate_ignore
  // ignore: unused_element
  void _showTryOnResult(String resultUrl, String itemName) {
    final isDark = AppTheme.isDark(context);
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Dialog(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.card)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg, AppSpacing.lg, AppSpacing.md, 0),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.checkroom_rounded,
                        color: AppColors.primaryBlue, size: 16),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Virtual Try-On',
                            style: AppTextStyles.dark.labelLarge.copyWith(
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary,
                            )),
                        Text(itemName,
                            style: AppTextStyles.dark.caption.copyWith(
                              color: isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lightTextMuted,
                            )),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.pop(ctx),
                    child: Container(
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkSurfaceElevated
                            : AppColors.lightSurfaceElevated,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.close_rounded,
                          size: 16,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            // Result image
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(AppRadius.card - 1)),
              child: Image.network(
                resultUrl,
                fit: BoxFit.contain,
                width: double.infinity,
                loadingBuilder: (_, child, progress) => progress == null
                    ? child
                    : Container(
                        height: 300,
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(
                              value: progress.expectedTotalBytes != null
                                  ? progress.cumulativeBytesLoaded /
                                      progress.expectedTotalBytes!
                                  : null,
                              color: AppColors.primaryBlue,
                              strokeWidth: 2.5,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text('Loading result…',
                                style: AppTextStyles.dark.caption.copyWith(
                                  color: isDark
                                      ? AppColors.darkTextMuted
                                      : AppColors.lightTextMuted,
                                )),
                          ],
                        ),
                      ),
                errorBuilder: (_, __, ___) => Container(
                  height: 200,
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.broken_image_rounded,
                          size: 48,
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.lightTextMuted),
                      const SizedBox(height: AppSpacing.sm),
                      Text('Could not load image',
                          style: AppTextStyles.dark.caption.copyWith(
                              color: isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lightTextMuted)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Called from Custom tab only (selected-panel remove + wardrobe card tap)
  void _toggleItem(WardrobeItemModel item) {
    final key = _slotKey(item);
    setState(() {
      if (_customSelectedItems[key] == item.id) {
        _customSelectedItems.remove(key);
      } else {
        _customSelectedItems[key] = item.id;
      }
      // Reset score and saved flag whenever selection changes
      _customScore       = null;
      _customFeedback    = '';
      _customStyle       = '';
      _savedCustomOutfitId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark   = AppTheme.isDark(context);
    // ── Read real data ──
    final appState = context.watch<AppStateProvider>();
    final outfits  = appState.outfits;         // real saved outfits
    final wardrobe = appState.wardrobe;         // real wardrobe items

    // ── Open panel when a new Discover preview arrives ──
    final currentPreviewId = appState.previewOutfit?.id;
    if (currentPreviewId != null && currentPreviewId != _lastPreviewId) {
      _lastPreviewId = currentPreviewId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _selectedOutfit = null);
        final preview = context.read<AppStateProvider>().previewOutfit;
        if (preview != null) {
          final items = context.read<AppStateProvider>().getItemsByIds(preview.itemIds);
          _openOutfitPanel(preview, items);
        }
      });
    } else if (currentPreviewId == null && _lastPreviewId != null) {
      _lastPreviewId = null;
    }

    // ── Handle "Try On" navigation from Saved Outfits screen ──
    final targetId = appState.tryOnOutfitId;
    if (targetId != null) {
      final target = outfits.where((o) => o.id == targetId).isNotEmpty
          ? outfits.firstWhere((o) => o.id == targetId)
          : null;
      if (target != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (context.read<AppStateProvider>().tryOnOutfitId == null) return;
          _tabController.animateTo(0);
          final items = appState.getItemsByIds(target.itemIds);
          _openOutfitPanel(target, items);
          context.read<AppStateProvider>().setTryOnOutfitId(null);
        });
      }
    }

    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkBackground
          : AppColors.lightBackground,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: Column(children: [
          _buildHeader(isDark),
          _buildTabBar(isDark),

          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // ── Tab 1: AI Outfits ──
                _buildAITab(isDark, outfits),
                // ── Tab 2: Custom from real wardrobe ──
                _buildCustomTab(isDark, wardrobe, outfits),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  // ── Header ──
  Widget _buildHeader(bool isDark) {
    return Container(
      padding: EdgeInsets.only(
        top:    MediaQuery.of(context).padding.top + AppSpacing.lg,
        left:   AppSpacing.screenHorizontal,
        right:  AppSpacing.screenHorizontal,
        bottom: AppSpacing.md,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(children: [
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
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(AppStrings.virtualTryOn,
                  style: AppTextStyles.dark.headlineSmall.copyWith(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                  )),
              const SizedBox(height: AppSpacing.xs),
              Text(AppStrings.threeDPreview,
                  style: AppTextStyles.dark.bodySmall.copyWith(
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  )),
            ]),
          ]),
          Builder(builder: (context) {
            final hasResult = (_tabController.index == 0
                    ? _aiTryOnResultUrl
                    : _customTryOnResultUrl)
                ?.isNotEmpty == true;
            final active = hasResult && !_isSavingScreenshot;
            return GestureDetector(
              onTap: active ? _handleScreenshot : null,
              child: AnimatedOpacity(
                duration: AppDurations.fast,
                opacity: hasResult ? 1.0 : 0.4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurface
                        : AppColors.lightSurface,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    border: Border.all(
                        color: isDark
                            ? AppColors.darkBorder
                            : AppColors.lightBorder),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (_isSavingScreenshot)
                      SizedBox(
                        width: AppSizes.iconSm,
                        height: AppSizes.iconSm,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                        ),
                      )
                    else
                      Icon(Icons.screenshot_rounded,
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.lightTextSecondary,
                          size: AppSizes.iconSm),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      _isSavingScreenshot ? 'Saving...' : AppStrings.screenshot,
                      style: AppTextStyles.dark.buttonSmall.copyWith(
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                    ),
                  ]),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  // ── Tab Bar ──
  Widget _buildTabBar(bool isDark) {
    return Container(
      margin: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal,
          vertical: AppSpacing.sm),
      height: 44,
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(AppRadius.full),
        border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: AppSizes.borderNormal),
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          gradient: const LinearGradient(colors: [
            AppColors.primaryBlueBright,
            AppColors.primaryBlueDark,
          ]),
          borderRadius: BorderRadius.circular(AppRadius.full),
          boxShadow: [
            BoxShadow(
                color: AppColors.primaryBlue.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 2))
          ],
        ),
        indicatorSize:    TabBarIndicatorSize.tab,
        indicatorPadding: const EdgeInsets.all(3),
        dividerColor:     Colors.transparent,
        labelColor:       Colors.white,
        unselectedLabelColor: isDark
            ? AppColors.darkTextMuted
            : AppColors.lightTextMuted,
        labelStyle: AppTextStyles.dark.labelLarge
            .copyWith(fontWeight: FontWeight.w600),
        unselectedLabelStyle: AppTextStyles.dark.labelLarge,
        tabs: const [
          Tab(text: AppStrings.aiOutfits),
          Tab(text: AppStrings.customOutfit),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  // TAB 1 — AI OUTFITS  (two rows + detail)
  // ─────────────────────────────────────────────
  Widget _buildAITab(bool isDark, List<OutfitModel> outfits) {
    final appState    = context.read<AppStateProvider>();
    final preview     = appState.previewOutfit;
    final todayEvents = appState.todayEvents;

    // ── Build (event, confirmed wardrobe items) pairs from Home-screen choices ─
    // Uses AppStateProvider confirmed outfits, not the old recommendedOutfitId.
    final List<(EventModel, List<WardrobeItemModel>)> todayEventItems = [
      for (final ev in todayEvents)
        (ev, () {
          if (!appState.isEventConfirmed(ev.id)) return <WardrobeItemModel>[];
          final outfit = appState.getConfirmedOutfit(ev.id);
          if (outfit == null) return <WardrobeItemModel>[];
          final rawItems = outfit['items'] as List? ?? [];
          final ids = rawItems
              .map((i) =>
                  (i as Map<String, dynamic>)['id'] as String? ?? '')
              .where((id) => id.isNotEmpty)
              .toList();
          return appState.getItemsByIds(ids);
        }()),
    ];

    // Determine selected outfit — Discover previews take priority
    final selected  = _selectedOutfit ?? preview;
    final isPreview = preview != null && selected?.id == preview.id;

    // Auto-load items for the first confirmed today's event (if nothing chosen)
    if (_selectedOutfit == null && _aiSelectedItems.isEmpty && !isPreview) {
      List<WardrobeItemModel>? firstConfirmed;
      for (final pair in todayEventItems) {
        if (pair.$2.isNotEmpty) { firstConfirmed = pair.$2; break; }
      }
      if (firstConfirmed != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          setState(() {
            for (final item in firstConfirmed!) {
              _aiSelectedItems[_slotKey(item)] = item.id;
            }
          });
        });
      }
    }

    return SingleChildScrollView(
      controller: _aiScrollController,
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: AppSpacing.lg),

          // ── Try-On result area ────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenHorizontal),
            child: _buildTryOnArea(isDark, AppColors.primaryBlue,
                tabIndex: 0, selectedItems: _aiSelectedItems),
          ),
          const SizedBox(height: AppSpacing.md),

          // ── Preview banner — only for unsaved Discover previews ──────────
          if (preview != null && !preview.isSaved) ...[
            Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenHorizontal),
              child: _buildPreviewBanner(isDark),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],

          // ── Today's Outfits ───────────────────────────────────────────────
          _buildRowHeader(isDark, "Today's Outfits",
              Icons.wb_sunny_rounded, AppColors.warning),
          const SizedBox(height: AppSpacing.sm),
          _buildTodayEventCards(isDark, todayEventItems, appState),
          const SizedBox(height: AppSpacing.sm),

          // ── Outfit selection panel (Today's event card OR Saved Outfit) ─
          if (_panelEvent != null || _panelOutfit != null) ...[
            _buildEventPanel(isDark),
            const SizedBox(height: AppSpacing.sm),
          ],

          const SizedBox(height: AppSpacing.lg),

          // ── Discover section ──────────────────────────────────────────────
          _buildRowHeader(isDark, 'Explore Outfits',
              Icons.auto_awesome_rounded, AppColors.primaryBlue,
              subtitle: 'Browse & try on outfits from Discover or your saved collection'),
          const SizedBox(height: AppSpacing.sm),
          _buildDiscoverNavCard(isDark),
          const SizedBox(height: AppSpacing.huge),
        ],
      ),
    );
  }

  // ── Row header ──
  Widget _buildRowHeader(
      bool isDark, String title, IconData icon, Color color,
      {String? subtitle}) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(icon, size: 14, color: color),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: AppTextStyles.dark.labelLarge.copyWith(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppTextStyles.dark.caption.copyWith(
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.lightTextMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Style → accent colour (matches Discover screen) ──
  Color _outfitStyleColor(String style) {
    switch (style) {
      case 'Formal':     return const Color(0xFF5C6BC0);
      case 'Sporty':     return const Color(0xFF26A69A);
      case 'Streetwear': return const Color(0xFFEF5350);
      case 'Bohemian':   return const Color(0xFFAB47BC);
      case 'Minimalist': return const Color(0xFF78909C);
      default:           return AppColors.primaryBlue;
    }
  }

  // ── Outfit card row — image-strip cards, tap opens detail sheet ──
  // ── AI Outfit detail + item-selection sheet ──────────────────────────────
  void _showAiOutfitSheet(
      OutfitModel outfit, List<WardrobeItemModel> items, bool isDark) {
    final styleColor = _outfitStyleColor(outfit.style);

    showModalBottomSheet(
      context:           context,
      isScrollControlled: true,
      useSafeArea:        true,
      backgroundColor:    Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          // helper — toggles an item in _aiSelectedItems and rebuilds both sheet + parent
          void toggleItem(WardrobeItemModel item) {
            final key = _slotKey(item);
            setState(() {                              // parent rebuild
              if (_aiSelectedItems[key] == item.id) {
                _aiSelectedItems.remove(key);
              } else {
                _aiSelectedItems[key] = item.id;
              }
              _aiTryOnResultUrl = null;
              _aiCardItems      = [];
            });
            setSheetState(() {});                     // sheet rebuild
          }

          final anySelected = _aiSelectedItems.isNotEmpty;

          return Container(
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            constraints: BoxConstraints(
                maxHeight:
                    MediaQuery.of(context).size.height * 0.88),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize:        MainAxisSize.min,
                crossAxisAlignment:  CrossAxisAlignment.stretch,
                children: [
                  // ── Drag handle ──────────────────────────────────────────
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 4),
                      child: Container(
                        width: 40, height: 4,
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkBorder
                              : AppColors.lightBorder,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),

                  // ── Header ───────────────────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg, 8, AppSpacing.lg, 0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                outfit.name,
                                style: AppTextStyles.dark.titleMedium
                                    .copyWith(
                                  color: isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.lightTextPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(children: [
                                // Style chip
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: styleColor.withOpacity(0.12),
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.full),
                                    border: Border.all(
                                        color: styleColor.withOpacity(0.35),
                                        width: 1),
                                  ),
                                  child: Text(
                                    outfit.style.isNotEmpty
                                        ? outfit.style
                                        : 'Style',
                                    style:
                                        AppTextStyles.dark.caption.copyWith(
                                      color: styleColor,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                // Count chip
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryBlue
                                        .withOpacity(0.08),
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.full),
                                    border: Border.all(
                                        color: AppColors.primaryBlue
                                            .withOpacity(0.2),
                                        width: 1),
                                  ),
                                  child: Text(
                                    '${items.length} items',
                                    style:
                                        AppTextStyles.dark.caption.copyWith(
                                      color: AppColors.primaryBlue,
                                    ),
                                  ),
                                ),
                              ]),
                            ],
                          ),
                        ),
                        // Score badge
                        if (outfit.score > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  AppColors.primaryBlueBright,
                                  AppColors.primaryBlueDark,
                                ],
                              ),
                              borderRadius:
                                  BorderRadius.circular(AppRadius.md),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primaryBlue
                                      .withOpacity(0.35),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                Text(
                                  '${outfit.score}',
                                  style:
                                      AppTextStyles.dark.titleSmall.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '/100',
                                  style:
                                      AppTextStyles.dark.caption.copyWith(
                                    color: Colors.white.withOpacity(0.7),
                                    fontSize: 9,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: AppSpacing.lg),
                  Divider(
                    height: 1,
                    color: isDark
                        ? AppColors.darkBorder
                        : AppColors.lightBorder,
                  ),

                  // ── Items list with selection toggles ────────────────────
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg, AppSpacing.md,
                        AppSpacing.lg, 0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Items in This Outfit',
                          style: AppTextStyles.dark.labelLarge.copyWith(
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary,
                          ),
                        ),
                        if (anySelected)
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                _aiSelectedItems.clear();
                                _aiTryOnResultUrl = null;
                                _aiCardItems      = [];
                              });
                              setSheetState(() {});
                            },
                            child: Text(
                              'Deselect all',
                              style: AppTextStyles.dark.labelSmall.copyWith(
                                  color: AppColors.error),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  ...items.map((item) {
                    final slotKey    = _slotKey(item);
                    final isSelected = _aiSelectedItems[slotKey] == item.id;
                    final color      = _itemColor(item.category, item.subcategory);
                    return InkWell(
                      onTap: () => toggleItem(item),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg, vertical: 8),
                        child: Row(children: [
                          // Thumbnail
                          Container(
                            width: 52, height: 52,
                            decoration: BoxDecoration(
                              color: color.withOpacity(0.1),
                              borderRadius:
                                  BorderRadius.circular(AppRadius.md),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.primaryBlue.withOpacity(0.5)
                                    : color.withOpacity(0.3),
                                width: isSelected ? 1.5 : 1,
                              ),
                            ),
                            child: item.imageUrl.isNotEmpty
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(
                                        AppRadius.md - 1),
                                    child: Image.network(item.imageUrl,
                                        width: 52,
                                        height: 52,
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, __, ___) =>
                                            Center(
                                              child: Icon(
                                                  _itemIcon(item.category, item.subcategory),
                                                  color: color,
                                                  size: 22),
                                            )),
                                  )
                                : Center(
                                    child: Icon(_itemIcon(item.category, item.subcategory),
                                        color: color, size: 22)),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          // Name + subcategory
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.name,
                                    style: AppTextStyles.dark.labelLarge
                                        .copyWith(
                                      color: isDark
                                          ? AppColors.darkTextPrimary
                                          : AppColors.lightTextPrimary,
                                    )),
                                const SizedBox(height: 2),
                                Text(
                                  item.subcategory.isNotEmpty
                                      ? item.subcategory
                                      : item.category,
                                  style: AppTextStyles.dark.caption.copyWith(
                                    color: isDark
                                        ? AppColors.darkTextMuted
                                        : AppColors.lightTextMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          // Category badge
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: color.withOpacity(0.1),
                              borderRadius:
                                  BorderRadius.circular(AppRadius.full),
                              border: Border.all(
                                  color: color.withOpacity(0.3), width: 1),
                            ),
                            child: Text(CategoryStyle.label(item.category, item.subcategory),
                                style: AppTextStyles.dark.caption.copyWith(
                                    color: color, fontSize: 9)),
                          ),
                          const SizedBox(width: 8),
                          // Select toggle
                          AnimatedContainer(
                            duration: AppDurations.fast,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              gradient: isSelected
                                  ? AppColors.primaryButtonGradient
                                  : null,
                              color: isSelected
                                  ? null
                                  : (isDark
                                      ? AppColors.darkSurfaceElevated
                                      : AppColors.lightSurfaceElevated),
                              borderRadius:
                                  BorderRadius.circular(AppRadius.full),
                              border: isSelected
                                  ? null
                                  : Border.all(
                                      color: isDark
                                          ? AppColors.darkBorder
                                          : AppColors.lightBorder),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isSelected
                                      ? Icons.check_rounded
                                      : Icons.add_rounded,
                                  size: 12,
                                  color: isSelected
                                      ? Colors.white
                                      : (isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.lightTextSecondary),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  isSelected ? 'Selected' : 'Select',
                                  style:
                                      AppTextStyles.dark.caption.copyWith(
                                    color: isSelected
                                        ? Colors.white
                                        : (isDark
                                            ? AppColors.darkTextSecondary
                                            : AppColors.lightTextSecondary),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ]),
                      ),
                    );
                  }),

                  const SizedBox(height: AppSpacing.lg),
                  Divider(
                      height: 1,
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.lightBorder),
                  const SizedBox(height: AppSpacing.md),

                  // ── Action buttons ───────────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
                    child: Column(children: [
                      // Try On button
                      GestureDetector(
                        onTap: anySelected
                            ? () {
                                Navigator.of(ctx).pop();
                                _handleOutfitTryOn();
                              }
                            : null,
                        child: Container(
                          width: double.infinity,
                          height: AppSizes.buttonHeightMd,
                          decoration: BoxDecoration(
                            gradient: anySelected
                                ? AppColors.primaryButtonGradient
                                : null,
                            color: anySelected
                                ? null
                                : (isDark
                                    ? AppColors.darkSurfaceElevated
                                    : AppColors.lightSurfaceElevated),
                            borderRadius:
                                BorderRadius.circular(AppRadius.full),
                            boxShadow: anySelected
                                ? [
                                    BoxShadow(
                                      color: AppColors.primaryBlue
                                          .withOpacity(0.35),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.accessibility_new_rounded,
                                color: anySelected
                                    ? Colors.white
                                    : (isDark
                                        ? AppColors.darkTextMuted
                                        : AppColors.lightTextMuted),
                                size: 18,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Text(
                                anySelected
                                    ? 'Try On ${_aiSelectedItems.length} Item${_aiSelectedItems.length == 1 ? '' : 's'}'
                                    : 'Select items to try on',
                                style: AppTextStyles.dark.button.copyWith(
                                  color: anySelected
                                      ? Colors.white
                                      : (isDark
                                          ? AppColors.darkTextMuted
                                          : AppColors.lightTextMuted),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      // Save / Share row
                      _buildActionRow(
                        isDark:   isDark,
                        isSaving: _isSaving,
                        isSaved:  outfit.isSaved,
                        onSave:   () {
                          Navigator.of(ctx).pop();
                          _handleSaveAIOutfit(outfit);
                        },
                        onShare:  () {},
                      ),
                    ]),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  static const _panelUpperBodyCats = {
    'tops', 'top', 'shirts', 'shirt', 'tshirts', 't-shirts', 'tshirt',
    'blouses', 'blouse', 'sweaters', 'sweater', 'hoodies', 'hoodie',
    'outerwear', 'jackets', 'jacket', 'coats', 'coat', 'blazers', 'blazer',
  };
  static const _panelSkipCats = {
    'shoes', 'shoe', 'footwear', 'sneakers', 'sneaker',
    'boots', 'boot', 'sandals', 'sandal', 'heels', 'heel',
    'accessories', 'accessory', 'acc',
    'watches', 'watch', 'bags', 'bag', 'hats', 'hat',
    'belts', 'belt', 'socks', 'sock', 'jewellery', 'jewelry',
  };

  // ── Opens the inline outfit panel for a confirmed event ──────────────────
  void _openEventPanel(EventModel ev, List<WardrobeItemModel> wardrobeItems) {
    final upperBodyItems = wardrobeItems
        .where((i) => _panelUpperBodyCats.contains(i.category.toLowerCase()))
        .toList();
    final hasConflict = upperBodyItems.length > 1;

    final Map<String, String> initial = {};
    bool upperBodySeeded = false;
    for (final item in wardrobeItems) {
      final cat = item.category.toLowerCase();
      if (_panelSkipCats.contains(cat)) continue;
      final key = _slotKey(item);
      if (_panelUpperBodyCats.contains(cat) && hasConflict) {
        if (!upperBodySeeded) { upperBodySeeded = true; initial[key] = item.id; }
      } else {
        initial[key] = item.id;
      }
    }

    // Clear any Discover preview so its banner disappears
    context.read<AppStateProvider>().clearPreviewOutfit();

    setState(() {
      _panelEvent      = ev;
      _panelOutfit     = null;
      _panelItems      = wardrobeItems;
      _panelSelected   = initial;
      _isPanelSaving   = false;
      _panelEventSaved   = false;
      _panelEventSavedId = null;
    });
  }

  // ── Opens the inline outfit panel for a saved outfit ─────────────────────
  void _openOutfitPanel(OutfitModel outfit, List<WardrobeItemModel> wardrobeItems) {
    final upperBodyItems = wardrobeItems
        .where((i) => _panelUpperBodyCats.contains(i.category.toLowerCase()))
        .toList();
    final hasConflict = upperBodyItems.length > 1;

    final Map<String, String> initial = {};
    bool upperBodySeeded = false;
    for (final item in wardrobeItems) {
      final cat = item.category.toLowerCase();
      if (_panelSkipCats.contains(cat)) continue;
      final key = _slotKey(item);
      if (_panelUpperBodyCats.contains(cat) && hasConflict) {
        if (!upperBodySeeded) { upperBodySeeded = true; initial[key] = item.id; }
      } else {
        initial[key] = item.id;
      }
    }

    setState(() {
      _panelOutfit       = outfit;
      _panelEvent        = null;
      _panelItems        = wardrobeItems;
      _panelSelected     = initial;
      _panelEventSaved   = false;
      _panelEventSavedId = null;
    });
  }

  // ── Inline outfit selection panel ────────────────────────────────────────
  Widget _buildEventPanel(bool isDark) {
    final wardrobeItems = _panelItems;

    // Resolve header content — event panel or saved-outfit panel
    final bool isOutfitPanel  = _panelOutfit != null;
    final bool isSavedOutfit  = isOutfitPanel
        ? (_panelOutfit?.isSaved ?? false)
        : _panelEventSaved;
    final String panelTitle   = isOutfitPanel
        ? (_panelOutfit!.name.isNotEmpty ? _panelOutfit!.name : 'Saved Outfit')
        : _panelEvent!.title;
    final String panelSubtitle = isOutfitPanel
        ? (isSavedOutfit ? 'Saved Outfit' : 'Discover Preview')
        : _panelEvent!.timeRange;
    final Color panelColor = isOutfitPanel
        ? (isSavedOutfit
            ? const Color(0xFF9C27B0)   // purple — matches Saved Outfits in Profile
            : AppColors.primaryBlue)    // blue — Discover preview
        : _eventColor(_panelEvent!);
    final IconData panelIcon = isOutfitPanel
        ? (isSavedOutfit
            ? Icons.favorite_rounded    // heart — saved outfit
            : Icons.explore_rounded)    // compass — Discover preview
        : _eventIcon(_panelEvent!);

    final upperBodyItems = wardrobeItems
        .where((i) => _panelUpperBodyCats.contains(i.category.toLowerCase()))
        .toList();
    final hasConflict = upperBodyItems.length > 1;

    void toggleItem(WardrobeItemModel item) {
      final cat = item.category.toLowerCase();
      final key = _slotKey(item);
      setState(() {
        if (_panelUpperBodyCats.contains(cat) && hasConflict) {
          for (final ub in upperBodyItems) { _panelSelected.remove(_slotKey(ub)); }
          if (_panelSelected.containsKey(key)) {
            _panelSelected.remove(key);
          } else {
            _panelSelected[key] = item.id;
          }
        } else {
          if (_panelSelected[key] == item.id) {
            _panelSelected.remove(key);
          } else {
            _panelSelected[key] = item.id;
          }
        }
      });
    }

    final selectedCount = _panelSelected.length;

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Header ───────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md, AppSpacing.md, AppSpacing.sm, AppSpacing.sm),
              child: Row(children: [
                Container(
                  width: 32, height: 32,
                  decoration: BoxDecoration(
                    color: panelColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(panelIcon, size: 16, color: panelColor),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(panelTitle,
                          style: AppTextStyles.dark.labelLarge.copyWith(
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.lightTextPrimary,
                            fontWeight: FontWeight.w700,
                          )),
                      Text(panelSubtitle,
                          style: AppTextStyles.dark.caption.copyWith(
                            color: panelColor.withOpacity(0.85),
                          )),
                    ],
                  ),
                ),
                if (hasConflict)
                  Container(
                    margin: const EdgeInsets.only(right: AppSpacing.sm),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      border:
                          Border.all(color: Colors.orange.withOpacity(0.35)),
                    ),
                    child: Text('Pick one top',
                        style: AppTextStyles.dark.caption.copyWith(
                          color: Colors.orange,
                          fontWeight: FontWeight.w600,
                          fontSize: 10,
                        )),
                  ),
                // Close button
                GestureDetector(
                  onTap: () {
                    // Also clear the Discover preview so its banner dismisses
                    context.read<AppStateProvider>().clearPreviewOutfit();
                    setState(() {
                      _panelEvent      = null;
                      _panelOutfit     = null;
                      _panelItems      = [];
                      _panelSelected   = {};
                      _isPanelSaving   = false;
                      _panelEventSaved   = false;
                      _panelEventSavedId = null;
                    });
                  },
                  child: Container(
                    width: 28, height: 28,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkSurfaceElevated
                          : AppColors.lightSurfaceElevated,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.close_rounded,
                        size: 16,
                        color: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted),
                  ),
                ),
              ]),
            ),

            Divider(height: 1,
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder),

            // ── Items ─────────────────────────────────────────────────────
            ...wardrobeItems.map((item) {
              final cat        = item.category.toLowerCase();
              final isSkip     = _panelSkipCats.contains(cat);
              final isUpper    = _panelUpperBodyCats.contains(cat);
              final key        = _slotKey(item);
              final isSelected = _panelSelected[key] == item.id;
              final color      = _itemColor(item.category, item.subcategory);

              return InkWell(
                onTap: isSkip ? null : () => toggleItem(item),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md, vertical: 8),
                  child: Row(children: [
                    // Thumbnail
                    Container(
                      width: 52, height: 52,
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(
                          color: color.withOpacity(isSelected ? 0.7 : 0.3),
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: item.imageUrl.isNotEmpty
                          ? ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(AppRadius.md - 1),
                              child: Image.network(item.imageUrl,
                                  width: 52,
                                  height: 52,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => Center(
                                      child: Icon(_itemIcon(item.category, item.subcategory),
                                          color: color, size: 22))),
                            )
                          : Center(
                              child: Icon(_itemIcon(item.category, item.subcategory),
                                  color: color, size: 22)),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    // Name + sub-category
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.name,
                              style: AppTextStyles.dark.labelLarge.copyWith(
                                color: isDark
                                    ? AppColors.darkTextPrimary
                                    : AppColors.lightTextPrimary,
                              )),
                          const SizedBox(height: 2),
                          Text(
                            item.subcategory.isNotEmpty
                                ? item.subcategory
                                : item.category,
                            style: AppTextStyles.dark.caption.copyWith(
                              color: isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lightTextMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    // Right-side control
                    if (isSkip)
                      const SizedBox.shrink()
                    else if (isUpper && hasConflict)
                      AnimatedContainer(
                        duration: AppDurations.fast,
                        width: 24, height: 24,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          gradient: isSelected
                              ? AppColors.primaryButtonGradient
                              : null,
                          color: isSelected
                              ? null
                              : (isDark
                                  ? AppColors.darkSurfaceElevated
                                  : AppColors.lightSurfaceElevated),
                          border: isSelected
                              ? null
                              : Border.all(
                                  color: isDark
                                      ? AppColors.darkBorder
                                      : AppColors.lightBorder),
                        ),
                        child: isSelected
                            ? const Icon(Icons.check_rounded,
                                size: 14, color: Colors.white)
                            : null,
                      )
                    else
                      AnimatedContainer(
                        duration: AppDurations.fast,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          gradient: isSelected
                              ? AppColors.primaryButtonGradient
                              : null,
                          color: isSelected
                              ? null
                              : (isDark
                                  ? AppColors.darkSurfaceElevated
                                  : AppColors.lightSurfaceElevated),
                          borderRadius: BorderRadius.circular(AppRadius.full),
                          border: isSelected
                              ? null
                              : Border.all(
                                  color: isDark
                                      ? AppColors.darkBorder
                                      : AppColors.lightBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isSelected
                                  ? Icons.check_rounded
                                  : Icons.add_rounded,
                              size: 12,
                              color: isSelected
                                  ? Colors.white
                                  : (isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.lightTextSecondary),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              isSelected ? 'Selected' : 'Select',
                              style: AppTextStyles.dark.caption.copyWith(
                                color: isSelected
                                    ? Colors.white
                                    : (isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.lightTextSecondary),
                                fontWeight: FontWeight.w600,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ]),
                ),
              );
            }),

            Divider(height: 1,
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder),

            // ── Try On button ──────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md, AppSpacing.md, AppSpacing.md, 0),
              child: GestureDetector(
                onTap: (selectedCount > 0 && !_aiIsApplyingTryOn)
                    ? () {
                        setState(() {
                          _aiSelectedItems
                            ..clear()
                            ..addAll(_panelSelected);
                          _selectedOutfit   = null;
                          _aiTryOnResultUrl = null;
                          _aiCardItems      = [];
                        });
                        _handleOutfitTryOn();
                      }
                    : null,
                child: Container(
                  width:  double.infinity,
                  height: AppSizes.buttonHeightMd,
                  decoration: BoxDecoration(
                    gradient: (selectedCount > 0 && !_aiIsApplyingTryOn)
                        ? AppColors.primaryButtonGradient
                        : null,
                    color: (selectedCount > 0 && !_aiIsApplyingTryOn)
                        ? null
                        : (isDark
                            ? AppColors.darkSurfaceElevated
                            : AppColors.lightSurfaceElevated),
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    boxShadow: (selectedCount > 0 && !_aiIsApplyingTryOn)
                        ? [
                            BoxShadow(
                              color: AppColors.primaryBlue.withOpacity(0.35),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_aiIsApplyingTryOn)
                        SizedBox(
                          width: 16, height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: isDark
                                ? AppColors.primaryBlueLight
                                : AppColors.primaryBlue,
                          ),
                        )
                      else
                        Icon(Icons.accessibility_new_rounded,
                            color: selectedCount > 0
                                ? Colors.white
                                : (isDark
                                    ? AppColors.darkTextMuted
                                    : AppColors.lightTextMuted),
                            size: 18),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        _aiIsApplyingTryOn
                            ? 'Generating…'
                            : (selectedCount > 0
                                ? 'Try On $selectedCount Item${selectedCount == 1 ? '' : 's'}'
                                : 'Select items to try on'),
                        style: AppTextStyles.dark.button.copyWith(
                          color: _aiIsApplyingTryOn
                              ? (isDark
                                  ? AppColors.primaryBlueLight
                                  : AppColors.primaryBlue)
                              : (selectedCount > 0
                                  ? Colors.white
                                  : (isDark
                                      ? AppColors.darkTextMuted
                                      : AppColors.lightTextMuted)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ── Save Outfit button ─────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.md),
              child: _buildPanelSaveButton(isDark, isSavedOutfit, isOutfitPanel),
            ),
          ],
        ),
      ),
    );
  }

  // ── Save button inside the outfit panel — matches Discover screen style ──
  Widget _buildPanelSaveButton(
      bool isDark, bool isSavedOutfit, bool isOutfitPanel) {
    return GestureDetector(
      onTap: _isPanelSaving ? null : () => _handlePanelSave(isOutfitPanel),
      child: Container(
        width: double.infinity,
        height: AppSizes.buttonHeightMd,
        decoration: BoxDecoration(
          gradient: isSavedOutfit
              ? null
              : const LinearGradient(
                  colors: [Color(0xFFEC4899), Color(0xFFBE185D)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
          color: isSavedOutfit
              ? const Color(0xFFEC4899).withOpacity(0.12)
              : null,
          borderRadius: BorderRadius.circular(AppRadius.button),
          border: isSavedOutfit
              ? Border.all(color: const Color(0xFFEC4899).withOpacity(0.5))
              : null,
          boxShadow: isSavedOutfit
              ? null
              : [
                  BoxShadow(
                    color: const Color(0xFFBE185D).withOpacity(0.35),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (_isPanelSaving)
            const SizedBox(
              width: 14, height: 14,
              child: CircularProgressIndicator(
                  strokeWidth: 1.5,
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFEC4899))),
            )
          else
            Icon(Icons.favorite_rounded,
                size: AppSizes.iconSm,
                color: isSavedOutfit
                    ? const Color(0xFFEC4899)
                    : Colors.white),
          const SizedBox(width: AppSpacing.xs),
          Text(
            _isPanelSaving
                ? 'Saving…'
                : (isSavedOutfit ? 'Saved Outfit' : 'Save Outfit'),
            style: AppTextStyles.dark.buttonSmall.copyWith(
              color: isSavedOutfit ? const Color(0xFFEC4899) : Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ]),
      ),
    );
  }

  // ── Handles saving from the panel (outfit or event-based selection) ───────
  Future<void> _handlePanelSave(bool isOutfitPanel) async {
    setState(() => _isPanelSaving = true);
    final appState = context.read<AppStateProvider>();

    try {
      // ── Event panel unsave ──────────────────────────────────────────────
      if (!isOutfitPanel && _panelEventSaved && _panelEventSavedId != null) {
        appState.removeOutfit(_panelEventSavedId!);
        setState(() {
          _panelEventSaved   = false;
          _panelEventSavedId = null;
        });
        if (mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(
              content: Text('"${_panelEvent?.title ?? 'Outfit'}" removed from saved outfits.'),
              backgroundColor: AppColors.error,
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2),
            ));
        }
        return;
      }

      if (isOutfitPanel && _panelOutfit != null) {
        final wasAlreadySaved = _panelOutfit!.isSaved;
        await _handleSaveAIOutfit(_panelOutfit!);
        // Toggle isSaved on the panel reference so the button reflects the new state
        if (mounted) {
          setState(() => _panelOutfit =
              _panelOutfit!.copyWith(isSaved: !wasAlreadySaved));
        }
      } else {
        // Event panel — save ALL outfit items (selected + skipped shoes/accessories)
        // Skipped items (shoes, accessories) were never added to _panelSelected,
        // so combine both sets to ensure the full outfit is saved.
        final skippedItems = _panelItems
            .where((i) => _panelSkipCats.contains(i.category.toLowerCase()));
        final allItemIds = {
          ..._panelSelected.values,
          ...skippedItems.map((i) => i.id),
        }.toList();

        if (allItemIds.isEmpty) return;

        final name = _panelEvent?.title ?? 'My Outfit';

        // Auto-rate the outfit before saving so the card shows a score
        int score = 0;
        String style = '';
        final userId = appState.user?.uid;
        if (userId != null) {
          try {
            final allItems = _panelItems
                .where((i) => allItemIds.contains(i.id))
                .toList();
            final result = await ApiService.rateCustomOutfit(
              userId: userId,
              items: allItems.map((i) => {
                'id':          i.id,
                'name':        i.name,
                'category':    i.category,
                'subcategory': i.subcategory,
                'color':       i.color,
                'style':       i.style,
              }).toList(),
            );
            score = (result['score'] as num?)?.toInt() ?? 0;
            style = result['style'] as String? ?? '';
          } catch (_) {
            // Rating failed — save with score 0
          }
        }

        if (!mounted) return;

        final newOutfit = OutfitModel(
          id:         AppStateProvider.generateId(),
          name:       name,
          style:      style,
          itemIds:    allItemIds,
          score:      score,
          isSaved:    true,
          sourceType: OutfitSource.custom,
          createdAt:  DateTime.now(),
        );
        appState.addOutfit(newOutfit);
        setState(() {
          _panelEventSaved   = true;
          _panelEventSavedId = newOutfit.id;
        });

        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text('"$name" saved to your outfits! ✨'),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ));
      }
    } finally {
      if (mounted) setState(() => _isPanelSaving = false);
    }
  }

  // ── Today's event cards — shows confirmed outfit items or "Choose outfit" ──
  Widget _buildTodayEventCards(
    bool isDark,
    List<(EventModel, List<WardrobeItemModel>)> items,
    AppStateProvider ap,
  ) {
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenHorizontal),
        child: Container(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md, vertical: AppSpacing.sm),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.calendar_today_outlined,
                size: 14,
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted),
            const SizedBox(width: AppSpacing.xs),
            Text(
              'No events today',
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

    return SizedBox(
      height: 118,
      child: ListView.separated(
        scrollDirection:  Axis.horizontal,
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenHorizontal),
        itemCount:        items.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, i) {
          final (ev, wardrobeItems) = items[i];
          final hasOutfit = wardrobeItems.isNotEmpty;
          final evColor   = _eventColor(ev);
          final evIcon    = _eventIcon(ev);

          // Card width: title row minimum + all thumbnails (no trailing margin on last).
          const double thumbSize    = 28;
          const double thumbSpacing = 4;
          final double thumbsWidth  =
              wardrobeItems.isEmpty
                  ? 0
                  : wardrobeItems.length * thumbSize +
                    (wardrobeItems.length - 1) * thumbSpacing;
          final double cardWidth    =
              max(170.0, thumbsWidth + AppSpacing.md * 2 + AppSpacing.md);

          return GestureDetector(
            onTap: hasOutfit
                ? () => _openEventPanel(ev, wardrobeItems)
                : () => ap.switchToTab(0),  // Go to Home to pick an outfit
            child: Container(
              width: cardWidth,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: evColor.withOpacity(0.08),
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(
                  color: hasOutfit
                      ? evColor.withOpacity(0.55)
                      : evColor.withOpacity(0.35),
                  width: hasOutfit ? 1.5 : 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: evColor.withOpacity(0.10),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment:  MainAxisAlignment.spaceBetween,
                children: [
                  // ── Top row: icon + title + time ────────────────────────
                  Row(children: [
                    Container(
                      width: 28, height: 28,
                      decoration: BoxDecoration(
                        color: evColor.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(evIcon, size: 14, color: evColor),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ev.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.dark.labelMedium.copyWith(
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            ev.timeRange,
                            style: AppTextStyles.dark.caption.copyWith(
                              color: evColor.withOpacity(0.85),
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ]),

                  // ── Bottom: all outfit thumbnails ────────────────────────
                  if (hasOutfit)
                    Row(children: [
                      ...wardrobeItems.map((item) => Container(
                        width: thumbSize, height: thumbSize,
                        margin: const EdgeInsets.only(right: thumbSpacing),
                        decoration: BoxDecoration(
                          color: evColor.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                              color: evColor.withOpacity(0.3), width: 1),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(5),
                          child: item.imageUrl.isNotEmpty
                              ? Image.network(item.imageUrl,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => Icon(
                                      _itemIcon(item.category, item.subcategory),
                                      size: 14, color: evColor))
                              : Icon(_itemIcon(item.category, item.subcategory),
                                  size: 14, color: evColor),
                        ),
                      )),
                    ])
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                      Flexible(
                        child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: evColor.withOpacity(0.12),
                          borderRadius:
                              BorderRadius.circular(AppRadius.full),
                          border: Border.all(
                              color: evColor.withOpacity(0.3), width: 1),
                        ),
                        child: Text(
                          ev.formality,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.dark.caption.copyWith(
                            color: evColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 10,
                          ),
                        ),
                      )),
                      const SizedBox(width: 4),
                      Text(
                        'Choose →',
                        style: AppTextStyles.dark.caption.copyWith(
                          color: evColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 10,
                        ),
                      ),
                    ]),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Event colour — mirrors calendar_screen.dart ───────────────────────────
  Color _eventColor(EventModel ev) {
    final r = _eventTitleIconAndColor(ev.title);
    if (r != null) return r.$2;
    switch (ev.formality) {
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

  // ── Event icon — mirrors calendar_screen.dart ─────────────────────────────
  IconData _eventIcon(EventModel ev) {
    final r = _eventTitleIconAndColor(ev.title);
    if (r != null) return r.$1;
    switch (ev.formality) {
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

  // ── Title-based icon + colour lookup (same keywords as calendar_screen) ───
  static (IconData, Color)? _eventTitleIconAndColor(String title) {
    final t = title.toLowerCase();
    bool has(List<String> kw) => kw.any(t.contains);
    if (has(['gym','workout','weightlifting','lifting','crossfit','fitness','aerobics','exercise'])) {
      return (Icons.fitness_center_rounded,    const Color(0xFFF97316));
    }
    if (has(['yoga','pilates','meditation','zumba'])) {
      return (Icons.self_improvement_rounded,  const Color(0xFF8B5CF6));
    }
    if (has(['running','jogging','marathon','sprint'])) {
      return (Icons.directions_run_rounded,    const Color(0xFFF97316));
    }
    if (has(['cycling','biking','bicycle','bike'])) {
      return (Icons.directions_bike_rounded,   const Color(0xFFF97316));
    }
    if (has(['swimming','swim'])) {
      return (Icons.pool_rounded,              const Color(0xFF0EA5E9));
    }
    if (has(['football','soccer'])) {
      return (Icons.sports_soccer_rounded,     const Color(0xFF22C55E));
    }
    if (has(['basketball'])) {
      return (Icons.sports_basketball_rounded, const Color(0xFFF97316));
    }
    if (has(['tennis','badminton','squash'])) {
      return (Icons.sports_tennis_rounded,     const Color(0xFFEAB308));
    }
    if (has(['golf'])) {
      return (Icons.golf_course_rounded,       const Color(0xFF22C55E));
    }
    if (has(['hiking','hike','trail','climbing','trekking'])) {
      return (Icons.terrain_rounded,           const Color(0xFF84CC16));
    }
    if (has(['boxing','martial arts','karate','judo','kickboxing','wrestling'])) {
      return (Icons.sports_kabaddi_rounded,    const Color(0xFFEF4444));
    }
    if (has(['dancing','dance'])) {
      return (Icons.music_note_rounded,        const Color(0xFFEC4899));
    }
    if (has(['skiing','snowboard','ski'])) {
      return (Icons.downhill_skiing_rounded,   const Color(0xFF0EA5E9));
    }
    if (has(['beach','surfing','surf'])) {
      return (Icons.beach_access_rounded,      const Color(0xFF0EA5E9));
    }
    if (has(['camping','camp'])) {
      return (Icons.forest_rounded,            const Color(0xFF22C55E));
    }
    if (has(['park','picnic','garden'])) {
      return (Icons.park_rounded,              const Color(0xFF22C55E));
    }
    if (has(['wedding','ceremony','marriage','engagement'])) {
      return (Icons.favorite_rounded,          const Color(0xFFEC4899));
    }
    if (has(['graduation','grad'])) {
      return (Icons.school_rounded,            const Color(0xFF2D7DD2));
    }
    if (has(['prom','gala','banquet','black tie','award'])) {
      return (Icons.star_rounded,              const Color(0xFFEAB308));
    }
    if (has(['interview'])) {
      return (Icons.work_rounded,              const Color(0xFF2D7DD2));
    }
    if (has(['meeting','conference','seminar','workshop'])) {
      return (Icons.groups_rounded,            const Color(0xFF2D7DD2));
    }
    if (has(['presentation','pitch'])) {
      return (Icons.present_to_all_rounded,    const Color(0xFF2D7DD2));
    }
    if (has(['networking','network'])) {
      return (Icons.people_rounded,            const Color(0xFF2D7DD2));
    }
    if (has(['date','romantic'])) {
      return (Icons.favorite_border_rounded,   const Color(0xFFEC4899));
    }
    if (has(['dinner','brunch','lunch','restaurant','dining'])) {
      return (Icons.restaurant_rounded,        const Color(0xFFEAB308));
    }
    if (has(['coffee','cafe'])) {
      return (Icons.local_cafe_rounded,        const Color(0xFF92400E));
    }
    if (has(['bbq','barbeque','barbecue','grill'])) {
      return (Icons.outdoor_grill_rounded,     const Color(0xFFEF4444));
    }
    if (has(['party','birthday','celebration'])) {
      return (Icons.celebration_rounded,       const Color(0xFF9C27B0));
    }
    if (has(['club','night out','nightclub','rave'])) {
      return (Icons.nightlife_rounded,         const Color(0xFF9C27B0));
    }
    if (has(['concert','gig','live music'])) {
      return (Icons.music_note_rounded,        const Color(0xFF9C27B0));
    }
    if (has(['festival','fair'])) {
      return (Icons.festival_rounded,          const Color(0xFFEC4899));
    }
    if (has(['shopping','mall'])) {
      return (Icons.shopping_bag_rounded,      const Color(0xFFEC4899));
    }
    if (has(['travel','trip','vacation','holiday','flight','airport'])) {
      return (Icons.flight_takeoff_rounded,    const Color(0xFF0EA5E9));
    }
    if (has(['road trip'])) {
      return (Icons.directions_car_rounded,    const Color(0xFF64748B));
    }
    if (has(['hangout','hang out','hanging','chill'])) {
      return (Icons.people_rounded,            const Color(0xFF22C55E));
    }
    return null;
  }

  // ── Two side-by-side navigation cards (Discover + Saved Outfits) ──
  Widget _buildDiscoverNavCard(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal),
      child: Row(
        children: [
          // ── Discover card ─────────────────────────────────────────────────
          Expanded(
            child: _buildShortcutCard(
              isDark:    isDark,
              icon:               Icons.explore_rounded,
              label:              'Discover',
              sublabel:           'AI recommendations',
              cardColor:          AppColors.primaryBlue,
              gradient:           AppColors.primaryButtonGradient,
              useTransparentIcon: true,
              onTap:              () => context.read<AppStateProvider>().switchToTab(4),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          // ── Saved Outfits card ────────────────────────────────────────────
          Expanded(
            child: _buildShortcutCard(
              isDark:    isDark,
              icon:               Icons.favorite_rounded,
              label:              'Saved Outfits',
              sublabel:           'Your favourites',
              cardColor:          const Color(0xFF9C27B0),
              gradient:           const LinearGradient(
                colors: [Color(0xFF9C27B0), Color(0xFF6A1B9A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              useTransparentIcon: true,
              onTap: () => AppRoutes.push(context, AppRoutes.savedOutfits),
            ),
          ),
        ],
      ),
    );
  }

  // ── Compact shortcut card used in the AI Recommendations section ──
  Widget _buildShortcutCard({
    required bool isDark,
    required IconData icon,
    required String label,
    required String sublabel,
    required Color cardColor,
    required Gradient gradient,
    required VoidCallback onTap,
    bool useTransparentIcon = false, // true → profile-screen style (transparent bg + colored icon)
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.lg),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(
            color: cardColor.withOpacity(0.25),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: cardColor.withOpacity(0.10),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Icon container — gradient+white (Discover) or transparent+colored (Saved Outfits)
            Container(
              width: 42, height: 42,
              decoration: BoxDecoration(
                gradient: useTransparentIcon ? null : gradient,
                color: useTransparentIcon ? cardColor.withOpacity(0.12) : null,
                borderRadius: BorderRadius.circular(12),
                boxShadow: useTransparentIcon ? [] : [
                  BoxShadow(
                    color: cardColor.withOpacity(0.38),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Icon(icon,
                  color: useTransparentIcon ? cardColor : Colors.white,
                  size: 20),
            ),
            const SizedBox(height: AppSpacing.md),
            // Label
            Text(
              label,
              style: AppTextStyles.dark.labelLarge.copyWith(
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            // Sublabel
            Text(
              sublabel,
              style: AppTextStyles.dark.caption.copyWith(
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            // "Open →" chip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: cardColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(AppRadius.full),
                border: Border.all(
                    color: cardColor.withOpacity(0.25), width: 1),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(
                  'Open',
                  style: AppTextStyles.dark.caption.copyWith(
                    color: cardColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(width: 3),
                Icon(Icons.arrow_forward_rounded, color: cardColor, size: 10),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  // ── Preview banner shown when outfit is not yet saved ──
  Widget _buildPreviewBanner(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.warning.withOpacity(0.15),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.warning.withOpacity(0.4)),
      ),
      child: Row(children: [
        Icon(Icons.visibility_rounded,
            color: AppColors.warning, size: AppSizes.iconSm),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            'Previewing from Discover — save it to keep it.',
            style: AppTextStyles.dark.bodySmall
                .copyWith(color: AppColors.warning),
          ),
        ),
        GestureDetector(
          onTap: () {
            context.read<AppStateProvider>().clearPreviewOutfit();
            setState(() => _selectedOutfit = null);
          },
          child: Icon(Icons.close_rounded,
              color: AppColors.warning, size: AppSizes.iconSm),
        ),
      ]),
    );
  }

  // ─────────────────────────────────────────────
  // TAB 2 — CUSTOM OUTFIT (real wardrobe items)
  // ─────────────────────────────────────────────
  Widget _buildCustomTab(
      bool isDark, List<WardrobeItemModel> wardrobe, List<OutfitModel> outfits) {
    final selectedItems = wardrobe
        .where((item) => _customSelectedItems.containsValue(item.id))
        .toList();

    return SingleChildScrollView(
      controller: _customScrollController,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: AppSpacing.lg),

        // ── Try-On result area — scrolls with the page ────────────────────
        _buildTryOnArea(isDark, AppColors.primaryBlue, tabIndex: 1, selectedItems: _customSelectedItems),
        const SizedBox(height: AppSpacing.md),

        // Selected items panel
        _buildSelectedPanel(selectedItems, isDark),
        const SizedBox(height: AppSpacing.md),

        // Score card — shown after rating
        if (_customScore != null) ...[
          _buildCustomScoreCard(isDark),
          const SizedBox(height: AppSpacing.md),
        ],

        // Action buttons — Rate (top) + Try On & Save (bottom row)
        if (selectedItems.isNotEmpty) ...[
          _buildCustomButtons(selectedItems, isDark, outfits),
          const SizedBox(height: AppSpacing.md),
        ],

        const SizedBox(height: AppSpacing.sm),

        // Wardrobe items list or empty
        wardrobe.isEmpty
            ? _buildEmptyWardrobeState(isDark)
            : _buildWardrobeList(wardrobe, isDark),

        const SizedBox(height: AppSpacing.huge),
      ]),
    );
  }

  // ── Rate Outfit button ──
  // ── Try On Outfit button ──────────────────────────────────────────────────
  // ── Custom tab: Rate (full-width) + Try On & Save (side by side) ─────────
  Widget _buildCustomButtons(
      List<WardrobeItemModel> selectedItems, bool isDark, List<OutfitModel> outfits) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // 1. Rate This Outfit — full width
      _buildRateButton(selectedItems, isDark),
      const SizedBox(height: AppSpacing.sm),
      // 2. Try On + Save — side by side
      Row(children: [
        Expanded(child: _buildTryOnOutfitButton(isDark)),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: _buildCustomSaveButton(selectedItems, isDark, outfits)),
      ]),
    ]);
  }

  /// Returns the ID of the saved outfit whose item-set exactly matches the
  /// current custom selection, or null if no match exists.
  String? _matchingSavedOutfitId(List<OutfitModel> outfits) {
    if (_customSelectedItems.isEmpty) return null;
    final selectedIds = _customSelectedItems.values.toSet();
    for (final o in outfits) {
      if (o.isSaved && o.itemIds.toSet().length == selectedIds.length &&
          o.itemIds.toSet().containsAll(selectedIds)) {
        return o.id;
      }
    }
    return null;
  }

  Widget _buildCustomSaveButton(
      List<WardrobeItemModel> selectedItems, bool isDark, List<OutfitModel> outfits) {
    const pink = Color(0xFFEC4899);
    const pinkDark = Color(0xFFBE185D);

    // Resolve the active saved outfit ID: session-saved OR pre-existing match
    final savedId = _savedCustomOutfitId ?? _matchingSavedOutfitId(outfits);
    final isSaved = savedId != null;

    void handleTap() {
      if (isSaved) {
        // Unsave
        context.read<AppStateProvider>().removeOutfit(savedId);
        setState(() => _savedCustomOutfitId = null);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Outfit removed from saved'),
          behavior: SnackBarBehavior.floating,
        ));
      } else {
        _handleSaveCustomOutfit(selectedItems);
      }
    }

    return GestureDetector(
      onTap: _isSaving ? null : handleTap,
      child: AnimatedContainer(
        duration: AppDurations.fast,
        height: AppSizes.buttonHeightMd,
        decoration: BoxDecoration(
          gradient: (_isSaving || isSaved)
              ? null
              : const LinearGradient(
                  colors: [pink, pinkDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
          color: isSaved
              ? pink.withOpacity(0.12)
              : _isSaving
                  ? (isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurfaceElevated)
                  : null,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: isSaved ? Border.all(color: pink.withOpacity(0.5)) : null,
          boxShadow: (_isSaving || isSaved)
              ? null
              : [
                  BoxShadow(
                    color: pinkDark.withOpacity(0.35),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (_isSaving)
            SizedBox(
              width: 16, height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: isDark ? AppColors.primaryBlueLight : AppColors.primaryBlue,
              ),
            )
          else
            Icon(Icons.favorite_rounded, color: isSaved ? pink : Colors.white, size: 18),
          const SizedBox(width: AppSpacing.sm),
          Text(
            _isSaving ? 'Saving…' : (isSaved ? 'Saved Outfit' : 'Save Outfit'),
            style: AppTextStyles.dark.button.copyWith(
              color: _isSaving
                  ? (isDark ? AppColors.primaryBlueLight : AppColors.primaryBlue)
                  : isSaved ? pink : Colors.white,
              fontSize: 13,
            ),
          ),
        ]),
      ),
    );
  }
  // ─────────────────────────────────────────────────────────────────────────

  Widget _buildTryOnOutfitButton(bool isDark) {
    // This button lives in the Custom Outfit tab — use _customIsApplyingTryOn
    // directly so AI-tab generation never disables/greys out this button.
    final applying = _customIsApplyingTryOn;
    return GestureDetector(
      onTap: applying ? null : _handleOutfitTryOn,
      child: AnimatedContainer(
        duration: AppDurations.fast,
        width: double.infinity,
        height: AppSizes.buttonHeightMd,
        decoration: BoxDecoration(
          gradient: applying ? null : AppColors.primaryButtonGradient,
          color: applying
              ? (isDark
                  ? AppColors.darkSurfaceElevated
                  : AppColors.lightSurfaceElevated)
              : null,
          borderRadius: BorderRadius.circular(AppRadius.full),
          boxShadow: applying
              ? null
              : [
                  BoxShadow(
                    color: AppColors.primaryBlue.withOpacity(0.35),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (applying)
            SizedBox(
              width: 16, height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: isDark
                    ? AppColors.primaryBlueLight
                    : AppColors.primaryBlue,
              ),
            )
          else
            const Icon(Icons.accessibility_new_rounded,
                color: Colors.white, size: 18),
          const SizedBox(width: AppSpacing.sm),
          Text(
            applying ? 'Generating…' : 'Try On Outfit',
            style: AppTextStyles.dark.button.copyWith(
              color: applying
                  ? (isDark
                      ? AppColors.primaryBlueLight
                      : AppColors.primaryBlue)
                  : Colors.white,
            ),
          ),
        ]),
      ),
    );
  }

  Widget _buildRateButton(
      List<WardrobeItemModel> selectedItems, bool isDark) {
    return GestureDetector(
      onTap: _isRating ? null : () => _handleRateOutfit(selectedItems),
      child: Container(
        width: double.infinity,
        height: AppSizes.buttonHeightMd,
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [
            AppColors.primaryBlueBright,
            AppColors.primaryBlueDark,
          ]),
          borderRadius: BorderRadius.circular(AppRadius.full),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryBlue.withOpacity(0.35),
              blurRadius: 14, offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: _isRating
              ? const SizedBox(
                  width: 20, height: 20,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2.5))
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.auto_awesome_rounded,
                      color: Colors.white, size: 16),
                  const SizedBox(width: AppSpacing.sm),
                  Text(_customScore != null ? 'Re-rate Outfit' : 'Rate This Outfit',
                      style: AppTextStyles.dark.button
                          .copyWith(color: Colors.white)),
                ]),
        ),
      ),
    );
  }

  // ── Score card shown after backend rating ──
  Widget _buildCustomScoreCard(bool isDark) {
    final score = _customScore!;
    final scoreColor = score >= 80
        ? const Color(0xFF10B981)   // emerald — great
        : score >= 60
            ? AppColors.warning     // amber — good
            : AppColors.error;      // red — needs work

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: scoreColor.withOpacity(0.4)),
        boxShadow: [
          BoxShadow(
            color: scoreColor.withOpacity(0.12),
            blurRadius: 16, offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(children: [
        // Score circle
        Container(
          width: 64, height: 64,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [scoreColor.withOpacity(0.2), scoreColor.withOpacity(0.05)],
              begin: Alignment.topLeft, end: Alignment.bottomRight,
            ),
            border: Border.all(color: scoreColor.withOpacity(0.5), width: 2),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('$score',
                style: AppTextStyles.dark.headlineSmall.copyWith(
                  color: scoreColor, fontWeight: FontWeight.w700, fontSize: 22)),
            Text('/100',
                style: AppTextStyles.dark.caption.copyWith(
                  color: scoreColor.withOpacity(0.8), fontSize: 9)),
          ]),
        ),
        const SizedBox(width: AppSpacing.md),
        // Info
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm, vertical: 2),
                decoration: BoxDecoration(
                  color: scoreColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  border: Border.all(color: scoreColor.withOpacity(0.3)),
                ),
                child: Text(
                  score >= 80 ? 'Great Match' : score >= 60 ? 'Good Look' : 'Needs Work',
                  style: AppTextStyles.dark.badge.copyWith(
                      color: scoreColor, fontSize: 10),
                ),
              ),
              if (_customStyle.isNotEmpty) ...[
                const SizedBox(width: AppSpacing.xs),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm, vertical: 2),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurfaceElevated
                        : AppColors.lightSurfaceElevated,
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                  child: Text(_customStyle,
                      style: AppTextStyles.dark.badge.copyWith(
                        color: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted,
                        fontSize: 10,
                      )),
                ),
              ],
            ]),
            if (_customFeedback.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(_customFeedback,
                  style: AppTextStyles.dark.bodySmall.copyWith(
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                    height: 1.4,
                  )),
            ],
          ]),
        ),
      ]),
    );
  }

  // ── Empty wardrobe state ──
  Widget _buildEmptyWardrobeState(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
      ),
      child: Column(children: [
        Icon(Icons.checkroom_outlined,
            size: AppSizes.iconXl,
            color: isDark
                ? AppColors.darkTextMuted
                : AppColors.lightTextMuted),
        const SizedBox(height: AppSpacing.md),
        Text('Your wardrobe is empty',
            style: AppTextStyles.dark.titleSmall.copyWith(
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            )),
        const SizedBox(height: AppSpacing.sm),
        Text('Add clothing items to your wardrobe\nto build custom outfits here.',
            textAlign: TextAlign.center,
            style: AppTextStyles.dark.bodySmall.copyWith(
              color: isDark
                  ? AppColors.darkTextMuted
                  : AppColors.lightTextMuted,
            )),
        const SizedBox(height: AppSpacing.lg),
        GestureDetector(
          onTap: () => AppRoutes.push(context, AppRoutes.addClothing),
          child: Container(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xxl, vertical: AppSpacing.md),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [
                AppColors.primaryBlueBright,
                AppColors.primaryBlueDark,
              ]),
              borderRadius: BorderRadius.circular(AppRadius.full),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primaryBlue.withOpacity(0.3),
                  blurRadius: 12, offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Text('Add Clothing',
                style: AppTextStyles.dark.button
                    .copyWith(color: Colors.white)),
          ),
        ),
      ]),
    );
  }

  // ── Real wardrobe list — grouped by category ──
  Widget _buildWardrobeList(
      List<WardrobeItemModel> wardrobe, bool isDark) {
    const categoryOrder = [
      'Tops', 'Bottoms', 'Jackets', 'Dresses', 'Shoes', 'Accessories'
    ];
    final Map<String, List<WardrobeItemModel>> grouped = {};
    for (final item in wardrobe) {
      grouped.putIfAbsent(item.category, () => []).add(item);
    }
    final sortedCategories = [
      ...categoryOrder.where((c) => grouped.containsKey(c)),
      ...grouped.keys.where((c) => !categoryOrder.contains(c)),
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(AppStrings.yourWardrobe,
          style: AppTextStyles.dark.sectionHeader.copyWith(
            color: isDark
                ? AppColors.darkTextPrimary
                : AppColors.lightTextPrimary,
          )),
      const SizedBox(height: AppSpacing.xs),
      Text(
        'Requires Top + Bottoms + Shoes — one per category',
        style: AppTextStyles.dark.caption.copyWith(
          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      ...sortedCategories.map(
          (cat) => _buildCategorySection(cat, grouped[cat]!, isDark)),
    ]);
  }

  // ── Category section with horizontal card scroll ──
  Widget _buildCategorySection(
      String category, List<WardrobeItemModel> items, bool isDark) {
    final color      = _itemColor(category);
    final slotLabel  = category == 'Accessories' ? '1 per type' : 'Select 1';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(_itemIcon(category), size: 14, color: color),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(category,
                  style: AppTextStyles.dark.labelLarge.copyWith(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                    fontWeight: FontWeight.w600,
                  )),
            ]),
            Text(slotLabel,
                style: AppTextStyles.dark.caption.copyWith(
                  color: isDark
                      ? AppColors.darkTextMuted
                      : AppColors.lightTextMuted,
                )),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        // Horizontal cards
        SizedBox(
          height: 132,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, i) {
              final item       = items[i];
              final isSelected = _customSelectedItems[_slotKey(item)] == item.id;
              return _buildItemCard(item, isSelected, isDark);
            },
          ),
        ),
      ]),
    );
  }

  // ── Single item card ──
  Widget _buildItemCard(
      WardrobeItemModel item, bool isSelected, bool isDark) {
    final color = _itemColor(item.category, item.subcategory);
    return GestureDetector(
      onTap: () => _toggleItem(item),
      child: AnimatedContainer(
        duration: AppDurations.fast,
        width: 88,
        decoration: BoxDecoration(
          color: isSelected
              ? color.withOpacity(0.12)
              : (isDark ? AppColors.darkSurface : AppColors.lightSurface),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: isSelected
                ? color
                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
            width: isSelected ? 2.0 : 1.0,
          ),
          boxShadow: isSelected
              ? [BoxShadow(
                  color: color.withOpacity(0.25),
                  blurRadius: 8, offset: const Offset(0, 2))]
              : null,
        ),
        child: Stack(children: [
          Column(children: [
            // Image area
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: item.imageUrl.isNotEmpty
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: Image.network(
                          item.imageUrl,
                          fit: BoxFit.contain,
                          width: double.infinity,
                          errorBuilder: (_, __, ___) => Center(
                              child: Icon(_itemIcon(item.category, item.subcategory),
                                  color: color, size: 26)),
                        ),
                      )
                    : Center(
                        child: Icon(_itemIcon(item.category, item.subcategory),
                            color: color, size: 26)),
              ),
            ),
            // Name label
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                  horizontal: 6, vertical: 5),
              decoration: BoxDecoration(
                color: isSelected ? color.withOpacity(0.08) : Colors.transparent,
                borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(AppRadius.md - 1)),
              ),
              child: Text(
                item.name,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.dark.caption.copyWith(
                  color: isSelected
                      ? color
                      : (isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary),
                  fontWeight:
                      isSelected ? FontWeight.w600 : FontWeight.w400,
                  fontSize: 10,
                ),
              ),
            ),
          ]),
          // Selected checkmark
          if (isSelected)
            Positioned(
              top: 4, right: 4,
              child: Container(
                width: 18, height: 18,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                        color: color.withOpacity(0.4), blurRadius: 4)
                  ],
                ),
                child: const Icon(Icons.check_rounded,
                    color: Colors.white, size: 11),
              ),
            ),
        ]),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // SHARED WIDGETS
  // ─────────────────────────────────────────────

  // ── IDM-VTON Try-On Area ──────────────────────────────────────────────────
  Widget _buildTryOnArea(bool isDark, Color accent,
      {required int tabIndex, required Map<String, String> selectedItems}) {
    final resultUrl       = tabIndex == 0 ? _aiTryOnResultUrl       : _customTryOnResultUrl;
    final cardItems       = tabIndex == 0 ? _aiCardItems             : _customCardItems;
    final isApplyingTryOn = tabIndex == 0 ? _aiIsApplyingTryOn       : _customIsApplyingTryOn;
    final hasTryOn        = resultUrl?.isNotEmpty == true;

    // When a result is available, expand to a 3:4 portrait ratio so the full
    // IDM-VTON output (768×1024) is visible without any cropping.
    // When empty, keep a compact fixed height for the placeholder / spinner.
    // Slightly taller when items are selected to accommodate the Try On button.
    final double areaHeight = hasTryOn
        ? double.infinity
        : (selectedItems.isNotEmpty ? 340.0 : 300.0);

    return Column(
      children: [
        Container(
          width: double.infinity,
          height: hasTryOn ? null : areaHeight,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDark
                  ? [AppColors.darkSurfaceElevated, AppColors.darkSurface]
                  : [AppColors.lightSurfaceElevated, AppColors.lightSurface],
            ),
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
          child: Stack(
            // Shrink-wrap to the image when a result is shown so nothing clips
            fit: hasTryOn ? StackFit.loose : StackFit.expand,
            children: [

            // ── Try-on result image (pinch-to-zoom) ───────────────────────
            if (hasTryOn)
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.card - 1),
                child: InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 4.0,
                  clipBehavior: Clip.none,
                  child: Image.network(
                    resultUrl!,
                    width: double.infinity,
                    fit: BoxFit.fitWidth,
                    loadingBuilder: (ctx, child, progress) =>
                        progress == null
                            ? child
                            : SizedBox(
                                height: 420,
                                child: Center(
                                  child: CircularProgressIndicator(
                                      color: accent, strokeWidth: 2)),
                              ),
                    errorBuilder: (ctx, err, st) => SizedBox(
                      height: 420,
                      child: Center(
                        child: Icon(Icons.broken_image_rounded,
                            color: isDark
                                ? AppColors.darkTextMuted
                                : AppColors.lightTextMuted,
                            size: 48),
                      ),
                    ),
                  ),
                ),
              ),

            // ── Placeholder (no result yet, not loading) ───────────────────
            if (!hasTryOn && !isApplyingTryOn)
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 64, height: 64,
                        decoration: BoxDecoration(
                          color: accent.withOpacity(0.1),
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: accent.withOpacity(0.35), width: 1.5),
                        ),
                        child: Icon(Icons.accessibility_new_rounded,
                            color: accent, size: 30),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        tabIndex == 1
                            ? 'Build & try on your outfit'
                            : 'Start your virtual try-on',
                        style: AppTextStyles.dark.titleSmall.copyWith(
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (tabIndex == 1) ...[
                        _buildHintRow(isDark,
                            icon: Icons.checkroom_rounded,
                            color: accent,
                            text: 'Select items from your wardrobe below'),
                        const SizedBox(height: AppSpacing.xs),
                        _buildHintRow(isDark,
                            icon: Icons.accessibility_new_rounded,
                            color: AppColors.primaryBlue,
                            text: 'Tap "Try On" to see how it looks'),
                        const SizedBox(height: AppSpacing.xs),
                        _buildHintRow(isDark,
                            icon: Icons.star_rounded,
                            color: AppColors.warning,
                            text: 'Rate it & save to your outfits'),
                      ] else ...[
                        _buildHintRow(isDark,
                            icon: Icons.wb_sunny_rounded,
                            color: AppColors.warning,
                            text: "Pick an outfit from Today's Outfits below"),
                        const SizedBox(height: AppSpacing.xs),
                        _buildHintRow(isDark,
                            icon: Icons.explore_rounded,
                            color: accent,
                            text: 'Browse outfits in the Discover screen'),
                        const SizedBox(height: AppSpacing.xs),
                        _buildHintRow(isDark,
                            icon: Icons.favorite_rounded,
                            color: AppColors.error,
                            text: 'Or try on your saved outfits'),
                      ],
                    ],
                  ),
                ),
              ),

            // ── Loading overlay ────────────────────────────────────────────
            if (isApplyingTryOn)
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.card - 1),
                  child: Container(
                    color: Colors.black.withOpacity(0.65),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(
                            color: accent, strokeWidth: 3),
                        const SizedBox(height: AppSpacing.lg),
                        Text('Generating try-on…',
                            style: AppTextStyles.dark.bodySmall
                                .copyWith(color: Colors.white)),
                        const SizedBox(height: AppSpacing.xs),
                        Text('This may take up to 1–2 minutes',
                            style: AppTextStyles.dark.caption.copyWith(
                                color: Colors.white.withOpacity(0.6))),
                      ],
                    ),
                  ),
                ),
              ),

            // ── AI badge (top-left) ────────────────────────────────────────
            if (!isApplyingTryOn)
              Positioned(
                top: AppSpacing.md, left: AppSpacing.md,
                child: _buildAIBadge(
                    hasTryOn ? const Color(0xFF10B981) : accent,
                    label: hasTryOn ? 'AI Try-On' : 'IDM-VTON'),
              ),

            // ── Clear button (top-right) ───────────────────────────────────
            if (hasTryOn && !isApplyingTryOn)
              Positioned(
                top: AppSpacing.md, right: AppSpacing.md,
                child: GestureDetector(
                  onTap: () => setState(() {
                    _tryOnResultUrl = null;
                    _cardItems = [];
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.45),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.close_rounded,
                          color: Colors.white, size: 11),
                      const SizedBox(width: 3),
                      Text('Clear',
                          style: AppTextStyles.dark.badge
                              .copyWith(color: Colors.white, fontSize: 9)),
                    ]),
                  ),
                ),
              ),
          ]),
        ),

        // ── Shoes & Accessories — product cards ────────────────────────────
        if (cardItems.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          _buildCardItemsRow(isDark, cardItems: cardItems),
        ],
      ],
    );
  }

  // ── AI badge ─────────────────────────────────────────────────────────────
  Widget _buildAIBadge(Color accent, {String label = 'AI Try-On'}) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color: accent.withOpacity(0.85),
        borderRadius: BorderRadius.circular(AppRadius.xs),
        boxShadow: [
          BoxShadow(
              color: accent.withOpacity(0.3),
              blurRadius: 6,
              offset: const Offset(0, 2))
        ],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 10),
        const SizedBox(width: 3),
        Text(label,
            style: AppTextStyles.dark.badge
                .copyWith(color: Colors.white, fontSize: 9)),
      ]),
    );
  }

  // ── Shoes / Accessories product card row ──────────────────────────────────
  Widget _buildCardItemsRow(bool isDark,
      {required List<Map<String, dynamic>> cardItems}) {
    const completeCategories = {
      'shoes', 'shoe', 'footwear', 'sneakers', 'sneaker',
      'boots', 'boot', 'sandals', 'sandal', 'heels', 'heel',
      'accessories', 'accessory',
    };

    // "Complete the look" = shoes & accessories (skipped by IDM-VTON)
    final completeCards = cardItems
        .where((c) =>
            completeCategories
                .contains((c['category'] as String? ?? '').toLowerCase()) ||
            (c['skipped'] as bool? ?? false))
        .toList();

    if (completeCards.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: AppSpacing.sm),
          child: Text('Complete the look',
              style: AppTextStyles.dark.bodySmall.copyWith(
                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                fontWeight: FontWeight.w600,
              )),
        ),
        SizedBox(
          height: 90,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: completeCards.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (ctx, i) => _buildSingleCard(isDark, completeCards[i]),
          ),
        ),
      ],
    );
  }

  Widget _buildSingleCard(bool isDark, Map<String, dynamic> item) {
    final imageUrl = item['image_url']   as String? ?? '';
    final category = item['category']    as String? ?? '';
    final sub      = item['subcategory'] as String? ?? '';
    final catColor = CategoryStyle.colorOf(category, sub);
    final catIcon  = CategoryStyle.iconOf(category, sub);
    final label    = (item['name'] as String?)?.isNotEmpty == true
        ? item['name'] as String
        : CategoryStyle.label(category, sub);

    return Container(
      width: 70,
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: catColor.withOpacity(0.4)),
      ),
      child: Column(children: [
        Expanded(
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadius.sm - 1)),
            child: imageUrl.isNotEmpty
                ? Image.network(imageUrl,
                    fit: BoxFit.contain,
                    width: double.infinity,
                    errorBuilder: (_, __, ___) => Center(
                        child: Icon(catIcon, color: catColor, size: 24)))
                : Center(child: Icon(catIcon, color: catColor, size: 24)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(3),
          child: Text(label,
              style: AppTextStyles.dark.caption.copyWith(
                fontSize: 9,
                color: catColor,
              ),
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center),
        ),
      ]),
    );
  }


  Color    _itemColor(String category, [String subcategory = '']) => CategoryStyle.colorOf(category, subcategory);
  IconData _itemIcon(String category,  [String subcategory = '']) => CategoryStyle.iconOf(category, subcategory);

  Widget _buildHintRow(bool isDark,
      {required IconData icon, required Color color, required String text}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: AppTextStyles.dark.bodySmall.copyWith(
                color: isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Selected items panel (Custom tab) — image thumbnails ──
  Widget _buildSelectedPanel(
      List<WardrobeItemModel> items, bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('${AppStrings.selectedItems} (${items.length})',
              style: AppTextStyles.dark.labelLarge.copyWith(
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              )),
          if (items.isNotEmpty)
            GestureDetector(
              onTap: () => setState(() {
                _customSelectedItems.clear();
                _customScore       = null;
                _customFeedback    = '';
                _customStyle       = '';
                _savedCustomOutfitId = null;
                _customTryOnResultUrl = null;
                _customCardItems      = [];
              }),
              child: Text('Clear all',
                  style: AppTextStyles.dark.labelSmall
                      .copyWith(color: AppColors.error)),
            ),
        ]),
        const SizedBox(height: AppSpacing.md),
        items.isEmpty
            ? Text('Select items from your wardrobe below',
                style: AppTextStyles.dark.bodySmall.copyWith(
                  color: isDark
                      ? AppColors.darkTextMuted
                      : AppColors.lightTextMuted,
                ))
            : SizedBox(
                height: 76,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  padding: const EdgeInsets.only(top: 6, right: 4),
                  itemCount: items.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(width: AppSpacing.sm),
                  itemBuilder: (context, i) {
                    final item  = items[i];
                    final color = _itemColor(item.category, item.subcategory);
                    return GestureDetector(
                      onTap: () => _toggleItem(item),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 56, height: 56,
                            decoration: BoxDecoration(
                              color: color.withOpacity(0.1),
                              borderRadius:
                                  BorderRadius.circular(AppRadius.sm),
                              border: Border.all(
                                  color: color.withOpacity(0.5), width: 1.5),
                            ),
                            child: item.imageUrl.isNotEmpty
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(
                                        AppRadius.sm - 1),
                                    child: Image.network(
                                      item.imageUrl,
                                      width: 56, height: 56,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, __, ___) => Center(
                                          child: Icon(
                                              _itemIcon(item.category, item.subcategory),
                                              color: color, size: 22)),
                                    ),
                                  )
                                : Center(
                                    child: Icon(_itemIcon(item.category, item.subcategory),
                                        color: color, size: 22)),
                          ),
                          // Remove badge
                          Positioned(
                            top: -4, right: -4,
                            child: Container(
                              width: 16, height: 16,
                              decoration: const BoxDecoration(
                                  color: AppColors.error,
                                  shape: BoxShape.circle),
                              child: const Icon(Icons.close_rounded,
                                  color: Colors.white, size: 10),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
      ]),
    );
  }

  // ── Action row ──
  Widget _buildActionRow({
    required bool isDark,
    required bool isSaving,
    required bool isSaved,
    required VoidCallback onSave,
    required VoidCallback onShare,
  }) {
    return Row(children: [
      Expanded(
        child: _ActionBtn(
          label:  AppStrings.share,
          icon:   Icons.share_rounded,
          primary: false,
          isDark: isDark,
          onTap:  onShare,
        ),
      ),
      const SizedBox(width: AppSpacing.sm),
      // ── Save / Saved toggle — rose gradient ──
      Expanded(
        flex: 2,
        child: GestureDetector(
          onTap: isSaving ? null : onSave,
          child: Container(
            height: AppSizes.buttonHeightMd,
            decoration: BoxDecoration(
              gradient: isSaved
                  ? null
                  : const LinearGradient(
                      colors: [Color(0xFFEC4899), Color(0xFFBE185D)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
              color: isSaved
                  ? const Color(0xFFEC4899).withOpacity(0.12)
                  : null,
              borderRadius: BorderRadius.circular(AppRadius.button),
              border: isSaved
                  ? Border.all(color: const Color(0xFFEC4899).withOpacity(0.5))
                  : null,
              boxShadow: isSaved
                  ? null
                  : [
                      BoxShadow(
                        color: const Color(0xFFBE185D).withOpacity(0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            child: Center(
              child: isSaving
                  ? const SizedBox(
                      width: 20, height: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2.5))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(
                        Icons.favorite_rounded,
                        size: AppSizes.iconSm,
                        color: isSaved
                            ? const Color(0xFFEC4899)
                            : Colors.white,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        isSaved ? 'Saved' : AppStrings.saveThisOutfit,
                        style: AppTextStyles.dark.buttonSmall.copyWith(
                          color: isSaved
                              ? const Color(0xFFEC4899)
                              : Colors.white,
                        ),
                      ),
                    ]),
            ),
          ),
        ),
      ),
    ]);
  }
}


// ─────────────────────────────────────────────
// 🔘 ACTION BUTTON
// ─────────────────────────────────────────────
class _ActionBtn extends StatelessWidget {
  const _ActionBtn({
    required this.label, required this.icon,
    required this.primary, required this.isDark,
    required this.onTap,
    // ignore: unused_element_parameter
    this.isLoading = false,
  });
  final String label; final IconData icon;
  final bool primary; final bool isDark;
  final VoidCallback onTap; final bool isLoading;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: isLoading ? null : onTap,
        child: Container(
          height: AppSizes.buttonHeightMd,
          decoration: BoxDecoration(
            gradient: primary
                ? const LinearGradient(colors: [
                    AppColors.primaryBlueBright,
                    AppColors.primaryBlueDark,
                  ])
                : null,
            color: primary
                ? null
                : (isDark ? AppColors.darkSurface : AppColors.lightSurface),
            borderRadius: BorderRadius.circular(AppRadius.button),
            border: primary
                ? null
                : Border.all(
                    color: isDark
                        ? AppColors.darkBorder
                        : AppColors.lightBorder),
            boxShadow: primary
                ? [BoxShadow(
                    color: AppColors.primaryBlue.withOpacity(0.3),
                    blurRadius: 12, offset: const Offset(0, 4))]
                : null,
          ),
          child: Center(
            child: isLoading
                ? const SizedBox(
                    width: 20, height: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2.5))
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(icon,
                        size: AppSizes.iconSm,
                        color: primary
                            ? Colors.white
                            : (isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary)),
                    const SizedBox(width: AppSpacing.sm),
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
        ),
      );
}

