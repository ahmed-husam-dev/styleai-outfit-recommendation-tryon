import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:styleai/core/constants/app_colors.dart';
import 'package:styleai/core/constants/app_constants.dart';
import 'package:styleai/core/routes/app_routes.dart';
import 'package:styleai/core/utils/category_style.dart';
import 'package:styleai/core/constants/app_text_styles.dart';
import 'package:styleai/core/theme/app_theme.dart';
import 'package:styleai/models/outfit_model.dart';
import 'package:styleai/models/wardrobe_item_model.dart';
import 'package:styleai/providers/app_state_provider.dart';
import 'package:styleai/services/api_service.dart';
import 'package:styleai/services/firestore_service.dart';

/// StyleAI — Discover Screen
/// Two tabs:
///   "For You"  — AI outfit recommendations from the user's wardrobe
///   "Essentials" — Missing wardrobe items with Amazon shopping links

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen>
    with TickerProviderStateMixin {
  late TabController    _tabController;
  late AnimationController _animController;
  late Animation<double>   _fadeAnim;

  // ── For You (Outfits) state ─────────────────────────
  bool                _isLoadingOutfits = false;
  String?             _outfitsError;
  List<_OutfitResult> _outfits          = [];
  final Set<String>   _dislikedIds      = {};
  String              _selectedStyle    = 'All';  // style filter chip selection

  // ── Essentials state ────────────────────────────────
  String              _priorityFilter   = 'All Items';
  String              _categoryFilter   = 'All';
  bool                _isLoadingEssentials = true;
  String?             _essentialsError;
  List<_MissingItem>  _essentialItems   = [];
  int                 _ownedCount       = 0;
  int                 _totalCount       = 0;
  double              _completionPct    = 0;
  final Map<String, List<AmazonProduct>> _productsByItem = {};

  // Track wardrobe size to detect deletions
  int _lastWardrobeCount = -1;

  @override
  void initState() {
    super.initState();
    _tabController  = TabController(length: 2, vsync: this);
    _animController = AnimationController(vsync: this, duration: AppDurations.slow);
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _animController.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _lastWardrobeCount = context.read<AppStateProvider>().wardrobeCount;
      _loadOutfits();
      _loadEssentials();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = context.watch<AppStateProvider>();

    // ── Sync isSaved flag whenever the provider changes ──────────────────
    // This covers the case where the user removes an outfit from the Saved
    // Outfits screen — the discover card must reflect the updated state.
    if (_outfits.isNotEmpty) {
      final savedIds = appState.savedOutfits.map((o) => o.id).toSet();
      for (final outfit in _outfits) {
        outfit.isSaved = savedIds.contains(outfit.id);
      }
    }

    // ── Reload outfits when wardrobe items are added or deleted ──────────
    final currentCount = appState.wardrobeCount;
    if (_lastWardrobeCount >= 0 && currentCount != _lastWardrobeCount) {
      _lastWardrobeCount = currentCount;
      // Reload both tabs so results stay in sync with the real wardrobe
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _loadOutfits();
          _loadEssentials();
        }
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _animController.dispose();
    super.dispose();
  }

  // ──────────────────────────────────────────────────────────
  // LOAD OUTFIT RECOMMENDATIONS
  // ──────────────────────────────────────────────────────────

  Future<void> _loadOutfits() async {
    setState(() { _isLoadingOutfits = true; _outfitsError = null; });
    try {
      final appState = context.read<AppStateProvider>();
      final userId   = appState.user?.uid ?? 'guest';

      // Build upcoming-events list for the recommendation engine
      final upcomingEvents = appState.upcomingEvents
          .map((e) => e.toRecommendMap())
          .toList();

      // Load persisted disliked IDs and recommendations in parallel
      final results = await Future.wait([
        ApiService.getRecommendations(
          userId:  userId,
          weather: appState.weather,
          events:  upcomingEvents.isNotEmpty ? upcomingEvents : null,
        ),
        if (userId != 'guest')
          FirestoreService.getDislikedOutfitIds(userId)
        else
          Future.value(<String>{}),
      ]);

      final result     = results[0] as Map<String, dynamic>;
      final disliked   = results[1] as Set<String>;
      final rawOutfits = result['outfits'] as List? ?? [];

      // Extract event outfit assignments and store in provider for HomeScreen
      final eventOutfitsRaw =
          result['event_outfits'] as Map<String, dynamic>? ?? {};
      if (eventOutfitsRaw.isNotEmpty && mounted) {
        final eventOutfitsFull = <String, Map<String, dynamic>>{};
        eventOutfitsRaw.forEach((eventName, outfitData) {
          try {
            final outfit = Map<String, dynamic>.from(outfitData as Map);
            final items  = outfit['items'] as List? ?? [];
            if (items.isNotEmpty) eventOutfitsFull[eventName] = outfit;
          } catch (_) {}
        });
        if (eventOutfitsFull.isNotEmpty) {
          context.read<AppStateProvider>().setEventOutfitItems(eventOutfitsFull);
        }
      }

      // Mark outfits that were previously saved
      final savedIds = appState.savedOutfits.map((o) => o.id).toSet();

      final outfits = rawOutfits
          .map((e) {
            final o = _OutfitResult.fromMap(e as Map<String, dynamic>);
            if (savedIds.contains(o.id)) o.isSaved = true;
            return o;
          })
          .toList()
        ..sort((a, b) => b.score.compareTo(a.score));

      if (mounted) {
        setState(() {
          _outfits       = outfits;
          _selectedStyle = 'All';   // reset filter on fresh load
          _dislikedIds.addAll(disliked);
          _isLoadingOutfits = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() { _outfitsError = e.message; _isLoadingOutfits = false; });
    } catch (_) {
      if (mounted) {
        setState(() {
        _outfitsError = 'Could not reach the backend. Make sure the server is running.';
        _isLoadingOutfits = false;
      });
      }
    }
  }

  // ──────────────────────────────────────────────────────────
  // LOAD ESSENTIALS
  // ──────────────────────────────────────────────────────────

  Future<void> _loadEssentials() async {
    setState(() { _isLoadingEssentials = true; _essentialsError = null; });
    try {
      final appState     = context.read<AppStateProvider>();
      final gender       = appState.user?.gender ?? 'men';
      final wardrobeItems = appState.wardrobe.map((item) => {
        'id': item.id, 'category': item.category,
        'color': item.color, 'style': item.style,
      }).toList();

      final result = await ApiService.getEssentials(
        userId:           appState.user?.uid ?? 'guest',
        gender:           gender,
        wardrobeItems:    wardrobeItems,
        stylePreferences: appState.user?.stylePreferences ?? [],
      );

      final mustHaves  = (result['missing_must_haves']  as List? ?? [])
          .map((e) => _MissingItem.fromMap(e, 'HIGH')).toList();
      final recommended = (result['missing_recommended'] as List? ?? [])
          .map((e) => _MissingItem.fromMap(e, 'MEDIUM')).toList();
      final allItems   = [...mustHaves, ...recommended];

      if (mounted) {
        setState(() {
          _essentialItems  = allItems;
          _ownedCount      = result['owned_count']       ?? 0;
          _totalCount      = result['total_essentials']  ?? 0;
          _completionPct   = (result['completion_pct']   ?? 0).toDouble();
          _isLoadingEssentials = false;
        });
      }

      // Fetch Amazon products in parallel
      final futures = allItems.map((item) async {
        try {
          final products = await ApiService.searchAmazonProducts(
            itemName: item.name, gender: gender, limit: 5,
          );
          if (mounted) setState(() => _productsByItem[item.name] = products);
        } catch (_) {}
      });
      await Future.wait(futures);

    } on ApiException catch (e) {
      if (mounted) setState(() { _essentialsError = e.message; _isLoadingEssentials = false; });
    } catch (_) {
      if (mounted) {
        setState(() {
        _essentialsError = 'Could not reach the backend. Make sure the server is running.';
        _isLoadingEssentials = false;
      });
      }
    }
  }

  // ──────────────────────────────────────────────────────────
  // ACTIONS
  // ──────────────────────────────────────────────────────────

  // ── Shared helper: build outfit_items payload for feedback API ──
  List<Map<String, dynamic>> _feedbackPayload(_OutfitResult result) =>
      result.items.map((i) => {
        'id':       i.id,
        'category': i.category,
        'name':     i.name,
        'color':    i.color,
        'style':    i.style,
      }).toList();

  void _toggleSaveOutfit(_OutfitResult result, {int selectedShoeIndex = 0}) {
    final appState = context.read<AppStateProvider>();
    final userId   = appState.user?.uid ?? 'guest';

    if (result.isSaved) {
      // ── Unsave ── (not a dislike, just removing from saved list)
      appState.removeOutfit(result.id);
      setState(() => result.isSaved = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Outfit removed from saved.'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
    } else {
      // ── Build item IDs, replacing the shoe with whichever the user selected ──
      final shoeOpts = result.shoeOptions;
      final selShoe  = shoeOpts.isNotEmpty
          ? shoeOpts[selectedShoeIndex.clamp(0, shoeOpts.length - 1)]
          : null;

      final itemIds = [
        for (final i in result.items)
          if (i.category != 'Shoes') i.id,
        if (selShoe != null && selShoe.id.isNotEmpty)
          selShoe.id
        else
          for (final i in result.items)
            if (i.category == 'Shoes') i.id,
      ];

      // ── Save — record as a like so the engine learns from it ──
      final outfit = OutfitModel(
        id:         result.id,
        name:       result.displayName,
        style:      result.style,
        itemIds:    itemIds,
        score:      result.score.round(),
        isSaved:    true,
        sourceType: OutfitSource.ai,
        createdAt:  DateTime.now(),
      );
      appState.addOutfit(outfit);
      setState(() => result.isSaved = true);

      // Fire-and-forget: tell backend the user liked this outfit
      ApiService.recordFeedback(
        userId:      userId,
        outfitItems: _feedbackPayload(result),
        liked:       true,
      );

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Outfit saved! View it in Saved Outfits.'),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
    }
  }

  void _dislikeOutfit(String id) {
    final matches = _outfits.where((o) => o.id == id);
    final result  = matches.isEmpty ? null : matches.first;
    setState(() => _dislikedIds.add(id));

    final userId = context.read<AppStateProvider>().user?.uid ?? 'guest';

    // Persist to Firestore so it's hidden across sessions
    if (userId != 'guest') {
      FirestoreService.addDislikedOutfit(userId, id);
    }

    // Fire-and-forget: tell backend the user disliked this outfit
    if (result != null) {
      ApiService.recordFeedback(
        userId:      userId,
        outfitItems: _feedbackPayload(result),
        liked:       false,
      );
    }
  }

  void _openOutfitDetail(_OutfitResult outfit) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _OutfitDetailSheet(
        outfit:    outfit,
        isDark:    AppTheme.isDark(context),
        onSave:    (shoeIdx) => _toggleSaveOutfit(outfit, selectedShoeIndex: shoeIdx),
        onDislike: () {
          Navigator.of(context).pop();
          _dislikeOutfit(outfit.id);
        },
        onTryOn:   () {
          final appState = context.read<AppStateProvider>();
          Navigator.of(context).pop();

          if (outfit.isSaved) {
            // Already saved — navigate directly to its card in Saved row
            appState.setTryOnOutfitId(outfit.id);
          } else {
            // Not saved — show as a preview with the banner
            final shoeOpts = outfit.shoeOptions;
            final selShoe  = shoeOpts.isNotEmpty ? shoeOpts[0] : null;
            final itemIds  = [
              for (final i in outfit.items)
                if (i.category != 'Shoes') i.id,
              if (selShoe != null && selShoe.id.isNotEmpty)
                selShoe.id
              else
                for (final i in outfit.items)
                  if (i.category == 'Shoes') i.id,
            ];
            appState.setPreviewOutfit(OutfitModel(
              id:         outfit.id,
              name:       outfit.displayName,
              style:      outfit.style,
              itemIds:    itemIds,
              score:      outfit.score.round(),
              isSaved:    false,
              sourceType: OutfitSource.ai,
              createdAt:  DateTime.now(),
            ));
          }

          appState.switchToTab(3);
        },
      ),
    );
  }

  Future<void> _openAmazon(_MissingItem item) async {
    final gender = context.read<AppStateProvider>().user?.gender ?? 'men';
    final url    = ApiService.amazonSearchUrl(item.name, gender: gender);
    final uri    = Uri.parse(url);
    if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openTaobao(_MissingItem item) async {
    final gender = context.read<AppStateProvider>().user?.gender ?? 'men';
    final query  = Uri.encodeQueryComponent('${item.name} $gender');
    final uri    = Uri.parse('https://s.taobao.com/search?q=$query');
    if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  // ──────────────────────────────────────────────────────────
  // FILTERED ESSENTIALS
  // ──────────────────────────────────────────────────────────

  List<_MissingItem> get _filteredItems => _essentialItems.where((item) {
    final matchesPriority = _priorityFilter == 'All Items' ||
        (_priorityFilter == 'Must Have'    && item.priority == 'HIGH') ||
        (_priorityFilter == 'Recommended' && item.priority == 'MEDIUM');
    final matchesCategory = _categoryFilter == 'All' || item.category == _categoryFilter;
    return matchesPriority && matchesCategory;
  }).toList();

  int get _highCount => _essentialItems.where((i) => i.priority == 'HIGH').length;
  int get _medCount  => _essentialItems.where((i) => i.priority == 'MEDIUM').length;

  /// Unique style labels present in the loaded outfits — used to build chips.
  List<String> get _availableStyles {
    final styles = _outfits
        .map((o) => o.style)
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return ['All', ...styles];
  }

  List<_OutfitResult> get _visibleOutfits {
    return _outfits.where((outfit) {
      if (_dislikedIds.contains(outfit.id)) return false;
      if (_selectedStyle != 'All' && outfit.style != _selectedStyle) return false;
      return true;
    }).toList();
  }

  // ──────────────────────────────────────────────────────────
  // BUILD
  // ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(isDark),
            _buildTabBar(isDark),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildOutfitsTab(isDark),
                  _buildEssentialsTab(isDark),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  // HEADER
  // ──────────────────────────────────────────────────────────

  Widget _buildHeader(bool isDark) {
    return Container(
      padding: EdgeInsets.only(
        top:    MediaQuery.of(context).padding.top + AppSpacing.lg,
        left:   AppSpacing.screenHorizontal,
        right:  AppSpacing.screenHorizontal,
        bottom: AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Discover',
            style: AppTextStyles.dark.headlineSmall.copyWith(
              color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'AI outfit picks & wardrobe essentials',
            style: AppTextStyles.dark.bodySmall.copyWith(
              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  // TAB BAR
  // ──────────────────────────────────────────────────────────

  Widget _buildTabBar(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal, vertical: AppSpacing.sm),
      child: Container(
        height: 42,
        decoration: BoxDecoration(
          color:        isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(AppRadius.full),
          border:       Border.all(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          ),
        ),
        child: TabBar(
          controller:           _tabController,
          indicator:            BoxDecoration(
            gradient:     const LinearGradient(
              colors: [AppColors.primaryBlueBright, AppColors.primaryBlueDark],
            ),
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          indicatorSize:        TabBarIndicatorSize.tab,
          dividerColor:         Colors.transparent,
          labelStyle:           AppTextStyles.dark.labelMedium.copyWith(
            fontWeight: FontWeight.w600, fontSize: 13,
          ),
          unselectedLabelStyle: AppTextStyles.dark.labelMedium.copyWith(
            fontWeight: FontWeight.w400, fontSize: 13,
          ),
          labelColor:           Colors.white,
          unselectedLabelColor: isDark
              ? AppColors.darkTextSecondary
              : AppColors.lightTextSecondary,
          tabs: const [
            Tab(text: 'For You'),
            Tab(text: 'Essentials'),
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  // FOR YOU TAB
  // ──────────────────────────────────────────────────────────

  Widget _buildOutfitsTab(bool isDark) {
    if (_isLoadingOutfits) {
      return const _LoadingState(message: 'Generating outfit recommendations…');
    }
    if (_outfitsError != null) {
      return _ErrorState(
        error:   _outfitsError!,
        onRetry: _loadOutfits,
        isDark:  isDark,
      );
    }

    final visible = _visibleOutfits;

    if (visible.isEmpty) {
      return _buildOutfitsEmpty(isDark);
    }

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        // ── Summary bar ──
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenHorizontal, vertical: AppSpacing.sm),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${visible.length} outfit${visible.length == 1 ? '' : 's'} for you',
                  style: AppTextStyles.dark.caption.copyWith(
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    setState(() {
                      _dislikedIds.clear();
                      _selectedStyle = 'All';
                    });
                    _loadOutfits();
                  },
                  child: Row(children: [
                    Icon(Icons.refresh_rounded,
                        size: AppSizes.iconXs, color: AppColors.primaryBlue),
                    const SizedBox(width: 4),
                    Text('Refresh',
                        style: AppTextStyles.dark.caption.copyWith(
                            color: AppColors.primaryBlue,
                            fontWeight: FontWeight.w600)),
                  ]),
                ),
              ],
            ),
          ),
        ),

        // ── Style filter chips ──
        SliverToBoxAdapter(
          child: _buildStyleChips(isDark),
        ),

        // ── Outfit cards ──
        SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => Padding(
              padding: EdgeInsets.only(
                left:   AppSpacing.screenHorizontal,
                right:  AppSpacing.screenHorizontal,
                bottom: AppSpacing.itemGap,
              ),
              child: _OutfitCard(
                outfit:    visible[index],
                rank:      index + 1,
                isDark:    isDark,
                onSave:    (shoeIdx) => _toggleSaveOutfit(visible[index], selectedShoeIndex: shoeIdx),
                onDislike: () => _dislikeOutfit(visible[index].id),
                onTap:     () => _openOutfitDetail(visible[index]),
              ),
            ),
            childCount: visible.length,
          ),
        ),

        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.huge)),
      ],
    );
  }

  // ── Style filter chips ──────────────────────────────────────────────────

  Widget _buildStyleChips(bool isDark) {
    final styles = _availableStyles;
    // Only show the row when there are actual style variants to filter
    if (styles.length <= 2) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: AppSizes.chipHeight + AppSpacing.md,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenHorizontal),
            itemCount: styles.length,
            separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, index) {
              final style    = styles[index];
              final selected = _selectedStyle == style;
              final count    = style == 'All'
                  ? _outfits.where((o) => !_dislikedIds.contains(o.id)).length
                  : _outfits
                        .where((o) =>
                            !_dislikedIds.contains(o.id) &&
                            o.style == style)
                        .length;

              return GestureDetector(
                onTap: () => setState(() => _selectedStyle = style),
                child: AnimatedContainer(
                  duration: AppDurations.normal,
                  padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
                  decoration: BoxDecoration(
                    gradient: selected
                        ? const LinearGradient(colors: [
                            AppColors.primaryBlueBright,
                            AppColors.primaryBlueDark,
                          ])
                        : null,
                    color: selected
                        ? null
                        : (isDark
                            ? AppColors.darkSurface
                            : AppColors.lightSurface),
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    border: Border.all(
                      color: selected
                          ? AppColors.primaryBlue
                          : (isDark
                              ? AppColors.darkBorder
                              : AppColors.lightBorder),
                    ),
                    boxShadow: selected
                        ? [
                            BoxShadow(
                              color: AppColors.primaryBlue.withOpacity(0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            )
                          ]
                        : null,
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(
                      style,
                      style: AppTextStyles.dark.labelMedium.copyWith(
                        color: selected
                            ? Colors.white
                            : (isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary),
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs, vertical: 1),
                      decoration: BoxDecoration(
                        color: selected
                            ? Colors.white.withOpacity(0.25)
                            : (isDark
                                ? AppColors.darkSurfaceElevated
                                : AppColors.lightSurfaceElevated),
                        borderRadius: BorderRadius.circular(AppRadius.full),
                      ),
                      child: Text(
                        '$count',
                        style: AppTextStyles.dark.labelSmall.copyWith(
                          fontSize: 9,
                          color: selected
                              ? Colors.white
                              : (isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.lightTextMuted),
                        ),
                      ),
                    ),
                  ]),
                ),
              );
            },
          ),
        ),
        // Gap between chips and first outfit card
        const SizedBox(height: AppSpacing.md),
      ],
    );
  }

  Widget _buildOutfitsEmpty(bool isDark) {
    final wardrobeEmpty = context.read<AppStateProvider>().wardrobe.isEmpty;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72, height: 72,
              decoration: BoxDecoration(
                color:  isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurfaceElevated,
                shape:  BoxShape.circle,
              ),
              child: Icon(
                wardrobeEmpty ? Icons.checkroom_outlined : Icons.style_outlined,
                color: AppColors.primaryBlue,
                size:  AppSizes.iconXl,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              wardrobeEmpty
                  ? 'Add items to your wardrobe first'
                  : 'No outfits generated yet',
              style: AppTextStyles.dark.titleSmall.copyWith(
                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              wardrobeEmpty
                  ? 'Once you have tops, bottoms and shoes, AI can build outfits for you.'
                  : 'Make sure your wardrobe has tops, bottoms and shoes, then tap Refresh.',
              style: AppTextStyles.dark.bodySmall.copyWith(
                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xl),
            GestureDetector(
              onTap: _loadOutfits,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xl, vertical: AppSpacing.md),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [AppColors.primaryBlueBright, AppColors.primaryBlueDark]),
                  borderRadius: BorderRadius.circular(AppRadius.button),
                ),
                child: const Text('Try Again',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────────────────
  // ESSENTIALS TAB
  // ──────────────────────────────────────────────────────────

  Widget _buildEssentialsTab(bool isDark) {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        // AI banner
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenHorizontal),
            child: _buildAIBanner(isDark),
          ),
        ),

        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.lg)),

        SliverToBoxAdapter(child: _buildPriorityFilters(isDark)),
        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.sm)),
        SliverToBoxAdapter(child: _buildCategoryFilters(isDark)),
        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.lg)),

        // Count + refresh
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenHorizontal),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _isLoadingEssentials
                      ? 'Analysing your wardrobe...'
                      : '${_filteredItems.length} items missing',
                  style: AppTextStyles.dark.caption.copyWith(
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  ),
                ),
                if (!_isLoadingEssentials && _essentialsError == null)
                  GestureDetector(
                    onTap: _loadEssentials,
                    child: Icon(Icons.refresh_rounded,
                        size: AppSizes.iconSm, color: AppColors.primaryBlue),
                  ),
              ],
            ),
          ),
        ),

        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.md)),

        // Content
        if (_isLoadingEssentials)
          const SliverToBoxAdapter(
              child: _LoadingState(message: 'Analysing your wardrobe...'))
        else if (_essentialsError != null)
          SliverToBoxAdapter(
              child: _ErrorState(
                  error: _essentialsError!,
                  onRetry: _loadEssentials,
                  isDark: isDark))
        else if (_filteredItems.isEmpty)
          SliverToBoxAdapter(child: _buildEssentialsEmpty(isDark))
        else
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => Padding(
                padding: EdgeInsets.only(
                  left:   AppSpacing.screenHorizontal,
                  right:  AppSpacing.screenHorizontal,
                  bottom: AppSpacing.itemGap,
                ),
                child: _MissingItemCard(
                  item:        _filteredItems[index],
                  isDark:      isDark,
                  products:    _productsByItem[_filteredItems[index].name],
                  onShopAmazon: () => _openAmazon(_filteredItems[index]),
                  onShopTaobao: () => _openTaobao(_filteredItems[index]),
                ),
              ),
              childCount: _filteredItems.length,
            ),
          ),

        const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.huge)),
      ],
    );
  }

  Widget _buildAIBanner(bool isDark) {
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
        border:       Border.all(color: AppColors.primaryBlue.withOpacity(0.3)),
        boxShadow: [BoxShadow(
          color:      AppColors.primaryBlue.withOpacity(0.08),
          blurRadius: AppConstants.shadowBlurMd, offset: const Offset(0, 4),
        )],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                gradient:     const LinearGradient(
                    colors: [AppColors.primaryBlueBright, AppColors.primaryBlueDark]),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: const Icon(Icons.fact_check_rounded,
                  color: Colors.white, size: AppSizes.iconSm),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('AI Wardrobe Analysis',
                  style: AppTextStyles.dark.titleSmall.copyWith(
                    color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                  )),
              Text('Based on your current wardrobe',
                  style: AppTextStyles.dark.caption.copyWith(
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  )),
            ])),
          ]),
          if (!_isLoadingEssentials && _essentialsError == null) ...[
            const SizedBox(height: AppSpacing.md),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Wardrobe completeness',
                  style: AppTextStyles.dark.caption.copyWith(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                  )),
              Text('$_ownedCount / $_totalCount essentials',
                  style: AppTextStyles.dark.caption.copyWith(
                    color: AppColors.primaryBlueLight, fontWeight: FontWeight.w600,
                  )),
            ]),
            const SizedBox(height: AppSpacing.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.full),
              child: LinearProgressIndicator(
                value:       _completionPct / 100,
                minHeight:   6,
                backgroundColor: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                valueColor: AlwaysStoppedAnimation<Color>(
                  _completionPct >= 80
                      ? AppColors.success
                      : _completionPct >= 50 ? AppColors.warning : AppColors.error,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Row(children: [
            _StatChip(label: '$_highCount Must Have', color: AppColors.error,   isDark: isDark),
            const SizedBox(width: AppSpacing.sm),
            _StatChip(label: '$_medCount Recommended', color: AppColors.warning, isDark: isDark),
          ]),
        ],
      ),
    );
  }

  Widget _buildPriorityFilters(bool isDark) {
    const filters = ['All Items', 'Must Have', 'Recommended'];
    return SizedBox(
      height: AppSizes.chipHeight + AppSpacing.md,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding:     const EdgeInsets.symmetric(horizontal: AppSpacing.screenHorizontal),
        itemCount:   filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          final filter   = filters[index];
          final isActive = _priorityFilter == filter;
          return GestureDetector(
            onTap: () => setState(() => _priorityFilter = filter),
            child: AnimatedContainer(
              duration: AppDurations.normal,
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
              decoration: BoxDecoration(
                gradient: isActive
                    ? const LinearGradient(
                        colors: [AppColors.primaryBlueBright, AppColors.primaryBlueDark])
                    : null,
                color:        isActive ? null : (isDark ? AppColors.darkSurface : AppColors.lightSurface),
                borderRadius: BorderRadius.circular(AppRadius.full),
                border: Border.all(
                  color: isActive
                      ? AppColors.primaryBlue
                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                ),
                boxShadow: isActive
                    ? [BoxShadow(color: AppColors.primaryBlue.withOpacity(0.3),
                          blurRadius: 8, offset: const Offset(0, 3))]
                    : null,
              ),
              child: Text(filter,
                  style: AppTextStyles.dark.labelMedium.copyWith(
                    color: isActive ? Colors.white
                        : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                  )),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCategoryFilters(bool isDark) {
    const categories = ['All', 'Tops', 'Bottoms', 'Shoes', 'Jackets', 'Accessories'];
    return SizedBox(
      height: AppSizes.chipHeight + AppSpacing.md,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding:     const EdgeInsets.symmetric(horizontal: AppSpacing.screenHorizontal),
        itemCount:   categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, index) {
          final cat      = categories[index];
          final isActive = _categoryFilter == cat;
          final chipColor = cat == 'All'
              ? AppColors.primaryBlue
              : CategoryStyle.color(cat);

          return GestureDetector(
            onTap: () => setState(() => _categoryFilter = cat),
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
                  color: isActive ? chipColor : chipColor.withOpacity(0.45),
                  width: isActive ? 1.5 : 1.0,
                ),
                boxShadow: isActive
                    ? [BoxShadow(
                        color: chipColor.withOpacity(0.35),
                        blurRadius: 8, offset: const Offset(0, 3))]
                    : null,
              ),
              child: Text(cat,
                  style: AppTextStyles.dark.labelMedium.copyWith(
                    color: isActive
                        ? Colors.white
                        : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                  )),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEssentialsEmpty(bool isDark) {
    final wardrobeEmpty = context.read<AppStateProvider>().wardrobe.isEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenHorizontal, vertical: AppSpacing.huge),
      child: Center(
        child: Column(
          children: [
            Container(
              width: 72, height: 72,
              decoration: BoxDecoration(
                color:  isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurfaceElevated,
                shape:  BoxShape.circle,
              ),
              child: Icon(
                wardrobeEmpty
                    ? Icons.checkroom_outlined
                    : Icons.check_circle_outline_rounded,
                color: wardrobeEmpty ? AppColors.warning : AppColors.success,
                size:  AppSizes.iconXl,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              wardrobeEmpty
                  ? 'Add items to your wardrobe first'
                  : 'Your wardrobe is complete! 🎉',
              style: AppTextStyles.dark.titleSmall.copyWith(
                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            if (wardrobeEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Once you add clothes to your wardrobe, AI will analyse what you\'re missing.',
                style: AppTextStyles.dark.bodySmall.copyWith(
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════
// OUTFIT CARD
// ══════════════════════════════════════════════════════════

class _OutfitCard extends StatefulWidget {
  const _OutfitCard({
    required this.outfit,
    required this.rank,
    required this.isDark,
    required this.onSave,
    required this.onDislike,
    required this.onTap,
  });
  final _OutfitResult            outfit;
  final int                      rank;
  final bool                     isDark;
  final void Function(int)       onSave;
  final VoidCallback             onDislike;
  final VoidCallback             onTap;

  @override
  State<_OutfitCard> createState() => _OutfitCardState();
}

class _OutfitCardState extends State<_OutfitCard> {
  // Index into outfit.shoeOptions — 0 = primary (best-scoring) shoe
  int _selectedShoeIndex = 0;

  Color get _styleColor {
    switch (widget.outfit.style) {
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
    final styleColor = _styleColor;

    // Show the score of the currently-selected shoe variant.
    // shoeOptions[i].score is the actual backend score for that shoe+outfit combo.
    // Falls back to the primary outfit score when no shoe options exist.
    final opts = widget.outfit.shoeOptions;
    final score = opts.isNotEmpty
        ? opts[_selectedShoeIndex.clamp(0, opts.length - 1)].score.round()
        : widget.outfit.score.round();

    return Container(
      decoration: BoxDecoration(
        color:        widget.isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border:       Border.all(
          color: widget.isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
        boxShadow: [BoxShadow(
          color:      Colors.black.withOpacity(widget.isDark ? 0.15 : 0.05),
          blurRadius: AppConstants.shadowBlurMd,
          offset:     const Offset(0, 4),
        )],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // ── Tappable upper section: images + selector + outfit info ──
          GestureDetector(
            onTap: widget.onTap,
            behavior: HitTestBehavior.opaque,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

          // ── Item Images Row ──
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _buildImagesRow()),
                const SizedBox(width: AppSpacing.md),
                _buildScoreBadge(score),
              ],
            ),
          ),

          // ── Shoe Selector (only rendered when there are 2+ shoe options) ──
          _buildShoeSelector(),

          // ── Outfit Info ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Rank badge
                    Container(
                      width: 28, height: 28,
                      decoration: BoxDecoration(
                        color: widget.rank == 1
                            ? const Color(0xFFFFD700).withOpacity(0.15)
                            : widget.rank == 2
                                ? Colors.grey.withOpacity(0.15)
                                : widget.rank == 3
                                    ? const Color(0xFFCD7F32).withOpacity(0.15)
                                    : AppColors.primaryBlue.withOpacity(0.08),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: widget.rank == 1
                              ? const Color(0xFFFFD700).withOpacity(0.6)
                              : widget.rank == 2
                                  ? Colors.grey.withOpacity(0.5)
                                  : widget.rank == 3
                                      ? const Color(0xFFCD7F32).withOpacity(0.5)
                                      : AppColors.primaryBlue.withOpacity(0.2),
                        ),
                      ),
                      child: Center(
                        child: Text(
                          '#${widget.rank}',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: widget.rank == 1
                                ? const Color(0xFFFFD700)
                                : widget.rank == 2
                                    ? Colors.grey.shade500
                                    : widget.rank == 3
                                        ? const Color(0xFFCD7F32)
                                        : (widget.isDark
                                            ? AppColors.darkTextMuted
                                            : AppColors.lightTextMuted),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        widget.outfit.displayName,
                        style: AppTextStyles.dark.titleSmall.copyWith(
                          color: widget.isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(children: [
                  // Style chip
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
                  // Item count chip
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md, vertical: AppSpacing.xs),
                    decoration: BoxDecoration(
                      color:        AppColors.primaryBlue.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      border:       Border.all(
                          color: AppColors.primaryBlue.withOpacity(0.2)),
                    ),
                    child: Text('${widget.outfit.items.length} items',
                        style: AppTextStyles.dark.badge.copyWith(
                            color: widget.isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary)),
                  ),
                ]),
              ],
            ),
          ),

              ], // end GestureDetector Column children
            ),   // end GestureDetector Column
          ),     // end GestureDetector

          const SizedBox(height: AppSpacing.md),
          Divider(height: 1,
              color: widget.isDark ? AppColors.darkBorder : AppColors.lightBorder),

          // ── Action Row ──
          Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg, vertical: AppSpacing.md),
            child: Row(
              children: [
                // Save / Unsave toggle
                Expanded(
                  child: GestureDetector(
                    onTap: () => widget.onSave(_selectedShoeIndex),
                    child: Container(
                      height: AppSizes.buttonHeightSm,
                      decoration: BoxDecoration(
                        gradient: widget.outfit.isSaved
                            ? null
                            : const LinearGradient(
                                colors: [Color(0xFFEC4899), Color(0xFFBE185D)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                        color: widget.outfit.isSaved
                            ? const Color(0xFFEC4899).withOpacity(0.12)
                            : null,
                        borderRadius: BorderRadius.circular(AppRadius.button),
                        border: widget.outfit.isSaved
                            ? Border.all(
                                color: const Color(0xFFEC4899).withOpacity(0.5))
                            : null,
                        boxShadow: widget.outfit.isSaved
                            ? null
                            : [
                                BoxShadow(
                                  color: const Color(0xFFBE185D).withOpacity(0.35),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                      ),
                      child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.favorite_rounded,
                              color: widget.outfit.isSaved
                                  ? const Color(0xFFEC4899)
                                  : Colors.white,
                              size: AppSizes.iconSm,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              widget.outfit.isSaved ? 'Saved Outfit' : 'Save Outfit',
                              style: AppTextStyles.dark.buttonSmall.copyWith(
                                color: widget.outfit.isSaved
                                    ? const Color(0xFFEC4899)
                                    : Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ]),
                    ),
                  ),
                ),

                const SizedBox(width: AppSpacing.sm),

                // Not for me
                GestureDetector(
                  onTap: widget.onDislike,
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
                    child: Icon(Icons.thumb_down_off_alt_rounded,
                        color: widget.isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted,
                        size: AppSizes.iconSm),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Images row — shows all non-shoe items then the currently selected shoe ──
  Widget _buildImagesRow() {
    const thumbSize = 64.0;
    const spacing   = AppSpacing.sm;

    // Selected shoe: from shoe_options (if any) or fall back to the shoe in items
    _OutfitItem? shoeItem;
    final opts = widget.outfit.shoeOptions;
    if (opts.isNotEmpty) {
      final idx = _selectedShoeIndex.clamp(0, opts.length - 1);
      shoeItem  = opts[idx].toOutfitItem();
    } else {
      final matches = widget.outfit.items.where((i) => i.category == 'Shoes');
      shoeItem = matches.isEmpty ? null : matches.first;
    }

    // Build full ordered list: non-shoe items + selected shoe, sorted by category
    final nonShoeItems = widget.outfit.items
        .where((item) => item.category != 'Shoes')
        .toList();
    final allItems = _sortedItems([
      ...nonShoeItems,
      if (shoeItem != null) shoeItem,
    ]);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (int i = 0; i < allItems.length; i++) ...[
            if (i > 0) const SizedBox(width: spacing),
            _ItemThumbnail(
                item: allItems[i], isDark: widget.isDark, size: thumbSize),
          ],
        ],
      ),
    );
  }

  // ── Shoe selector row ───────────────────────────────────────────────────────
  // The alternatives list is FIXED: always shoes[1, 2, 3 …].
  // Shoe[0] (the best) lives in the main images row and NEVER drops down here.
  //
  // Tapping an alternative   → shows it in the main row (highlighted with border).
  // Tapping the same tile again → deselects, main row reverts to shoe[0] (best).
  Widget _buildShoeSelector() {
    final opts = widget.outfit.shoeOptions;
    if (opts.length <= 1) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(
              Icons.directions_walk_outlined,
              size: 12,
              color: widget.isDark
                  ? AppColors.darkTextMuted
                  : AppColors.lightTextMuted,
            ),
            const SizedBox(width: 4),
            Text(
              'Also works with',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: widget.isDark
                    ? AppColors.darkTextMuted
                    : AppColors.lightTextMuted,
              ),
            ),
            const Spacer(),
            // "↺ Best" reset button — only visible when an alternative is active
            if (_selectedShoeIndex != 0)
              GestureDetector(
                onTap: () => setState(() => _selectedShoeIndex = 0),
                child: Row(children: [
                  const Icon(Icons.refresh_rounded,
                      size: 11, color: AppColors.primaryBlue),
                  const SizedBox(width: 3),
                  Text(
                    'Best',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                ]),
              ),
          ]),
          const SizedBox(height: AppSpacing.sm),
          // Always shoes[1..N] — shoe[0] never appears here
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (int i = 1; i < opts.length; i++) ...[
                  if (i > 1) const SizedBox(width: AppSpacing.sm),
                  _buildShoeTile(i),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // A single alternative shoe tile.
  // Highlighted when it is the active selection.
  // Tapping the active tile deselects it → best shoe (index 0) is restored.
  Widget _buildShoeTile(int index) {
    final isActive = index == _selectedShoeIndex;

    return GestureDetector(
      onTap: () => setState(() {
        // Tap active tile → go back to best shoe; tap inactive tile → select it
        _selectedShoeIndex = isActive ? 0 : index;
      }),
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
        child: _ItemThumbnail(
          item:   widget.outfit.shoeOptions[index].toOutfitItem(),
          isDark: widget.isDark,
          size:   52.0,
        ),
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

// ══════════════════════════════════════════════════════════
// ITEM THUMBNAIL
// ══════════════════════════════════════════════════════════

class _ItemThumbnail extends StatelessWidget {
  const _ItemThumbnail({required this.item, required this.isDark, this.size = 64});
  final _OutfitItem item;
  final bool        isDark;
  final double      size;

  // API items already use specific category names (Watch, Hat…) — no subcategory needed.
  IconData get _icon  => CategoryStyle.iconOf(item.category);
  Color    get _color => CategoryStyle.colorOf(item.category);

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
                errorBuilder: (_, __, ___) => Center(
                    child: Icon(_icon, color: c, size: AppSizes.iconMd)),
              ),
            )
          : Center(child: Icon(_icon, color: c, size: AppSizes.iconMd)),
    );
  }
}

// ══════════════════════════════════════════════════════════
// LOADING STATE
// ══════════════════════════════════════════════════════════

class _LoadingState extends StatelessWidget {
  const _LoadingState({this.message = 'Loading...'});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60),
      child: Center(
        child: Column(children: [
          const CircularProgressIndicator(color: AppColors.primaryBlue),
          const SizedBox(height: AppSpacing.lg),
          Text(message),
        ]),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════
// ERROR STATE
// ══════════════════════════════════════════════════════════

class _ErrorState extends StatelessWidget {
  const _ErrorState(
      {required this.error, required this.onRetry, required this.isDark});
  final String       error;
  final VoidCallback onRetry;
  final bool         isDark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.screenHorizontal),
      child: Column(children: [
        Icon(Icons.wifi_off_rounded,
            size: AppSizes.iconXxl, color: AppColors.error),
        const SizedBox(height: AppSpacing.md),
        Text(error,
            textAlign: TextAlign.center,
            style: AppTextStyles.dark.bodySmall.copyWith(
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            )),
        const SizedBox(height: AppSpacing.lg),
        GestureDetector(
          onTap: onRetry,
          child: Container(
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl, vertical: AppSpacing.md),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [AppColors.primaryBlueBright, AppColors.primaryBlueDark]),
              borderRadius: BorderRadius.circular(AppRadius.button),
            ),
            child: const Text('Try Again',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ),
      ]),
    );
  }
}

// ══════════════════════════════════════════════════════════
// STAT CHIP
// ══════════════════════════════════════════════════════════

class _StatChip extends StatelessWidget {
  const _StatChip(
      {required this.label, required this.color, required this.isDark});
  final String label;
  final Color  color;
  final bool   isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color:        color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(AppRadius.full),
        border:       Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(label, style: AppTextStyles.dark.badge.copyWith(color: color)),
    );
  }
}

// ══════════════════════════════════════════════════════════
// MISSING ITEM CARD  (with Amazon products)
// ══════════════════════════════════════════════════════════

class _MissingItemCard extends StatefulWidget {
  const _MissingItemCard({
    required this.item,
    required this.isDark,
    required this.products,
    required this.onShopAmazon,
    required this.onShopTaobao,
  });
  final _MissingItem              item;
  final bool                      isDark;
  final List<AmazonProduct>?      products;
  final VoidCallback              onShopAmazon;
  final VoidCallback              onShopTaobao;

  @override
  State<_MissingItemCard> createState() => _MissingItemCardState();
}

class _MissingItemCardState extends State<_MissingItemCard> {
  bool _whyExpanded = false;

  // _MissingItem uses specific category names from the API — no subcategory needed.
  IconData get _categoryIcon  => CategoryStyle.iconOf(widget.item.category);
  Color    get _categoryColor => CategoryStyle.colorOf(widget.item.category);

  Future<void> _openProduct(AmazonProduct product) async {
    final uri = Uri.parse(product.url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isHigh = widget.item.priority == 'HIGH';
    final color  = _categoryColor;

    return Container(
      decoration: BoxDecoration(
        color:        widget.isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: isHigh
              ? AppColors.error.withOpacity(0.35)
              : (widget.isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        boxShadow: [BoxShadow(
          color:      Colors.black.withOpacity(widget.isDark ? 0.15 : 0.05),
          blurRadius: AppConstants.shadowBlurMd, offset: const Offset(0, 4),
        )],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: Container(
                    width: 56, height: 56,
                    decoration: BoxDecoration(
                      color: widget.products != null && widget.products!.isNotEmpty
                          ? Colors.white
                          : color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border:       Border.all(color: color.withOpacity(0.3)),
                    ),
                    child: widget.products == null
                        ? Center(child: SizedBox(width: 20, height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: color)))
                        : widget.products!.isNotEmpty
                            ? Image.network(
                                widget.products!.first.imageUrl,
                                width: 56, height: 56, fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) =>
                                    Center(child: Icon(_categoryIcon, color: color, size: AppSizes.iconLg)),
                              )
                            : Center(child: Icon(_categoryIcon, color: color, size: AppSizes.iconLg)),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.item.category.toUpperCase(),
                      style: AppTextStyles.dark.caption.copyWith(
                          color: color, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
                  const SizedBox(height: 2),
                  Text(widget.item.name,
                      style: AppTextStyles.dark.titleSmall.copyWith(
                          color: widget.isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary)),
                  const SizedBox(height: AppSpacing.sm),
                  _PriorityBadge(priority: widget.item.priority, isHigh: isHigh),
                ])),
              ]),
              const SizedBox(height: AppSpacing.md),
              GestureDetector(
                onTap: () => setState(() => _whyExpanded = !_whyExpanded),
                child: Row(children: [
                  Icon(Icons.lightbulb_outline_rounded,
                      color: AppColors.primaryBlueLight, size: AppSizes.iconXs),
                  const SizedBox(width: AppSpacing.xs),
                  Text('Why you need this',
                      style: AppTextStyles.dark.labelMedium.copyWith(
                          color: AppColors.primaryBlueLight)),
                  const Spacer(),
                  Icon(
                    _whyExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: AppColors.primaryBlueLight, size: AppSizes.iconSm,
                  ),
                ]),
              ),
              if (_whyExpanded) ...[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color:        AppColors.primaryBlue.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    border:       Border.all(color: AppColors.primaryBlue.withOpacity(0.2)),
                  ),
                  child: Text(widget.item.reason,
                      style: AppTextStyles.dark.bodySmall.copyWith(
                        color: widget.isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary)),
                ),
              ],
            ]),
          ),

          Divider(height: 1,
              color: widget.isDark ? AppColors.darkBorder : AppColors.lightBorder),

          // Shop Section
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Row(children: [
                  const Text('🛍️', style: TextStyle(fontSize: 14)),
                  const SizedBox(width: AppSpacing.xs),
                  Text('Shop Now',
                      style: AppTextStyles.dark.labelMedium.copyWith(
                        color: widget.isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                        fontWeight: FontWeight.w600,
                      )),
                ]),
                if (widget.products == null)
                  const SizedBox(width: 16, height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Color(0xFFFF9900))),
              ]),
              if (widget.products == null) ...[
                const SizedBox(height: AppSpacing.md),
                const Center(child: CircularProgressIndicator(
                    color: Color(0xFFFF9900), strokeWidth: 2)),
                const SizedBox(height: AppSpacing.md),
              ],
              if (widget.products != null && widget.products!.isEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                _ShopButton(label: 'Search on Amazon', onTap: widget.onShopAmazon,
                    bgColor: const Color(0xFFFF9900), textColor: Colors.black87, emoji: '🛒'),
                const SizedBox(height: AppSpacing.sm),
                _ShopButton(label: 'Search on Taobao', onTap: widget.onShopTaobao,
                    bgColor: const Color(0xFFE43225), textColor: Colors.white, emoji: '🔶'),
              ],
              if (widget.products != null && widget.products!.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  height: 260,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount:       widget.products!.length,
                    separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
                    itemBuilder: (context, i) => _AmazonProductCard(
                      product: widget.products![i],
                      isDark:  widget.isDark,
                      onTap:   () => _openProduct(widget.products![i]),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                _ShopButton(label: 'Also search on Taobao', onTap: widget.onShopTaobao,
                    bgColor: const Color(0xFFE43225), textColor: Colors.white, emoji: '🔶'),
              ],
            ]),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════
// SHOP BUTTON (reusable)
// ══════════════════════════════════════════════════════════

class _ShopButton extends StatelessWidget {
  const _ShopButton({
    required this.label,
    required this.onTap,
    required this.bgColor,
    required this.textColor,
    required this.emoji,
  });
  final String     label;
  final VoidCallback onTap;
  final Color      bgColor;
  final Color      textColor;
  final String     emoji;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity, height: AppSizes.buttonHeightSm,
        decoration: BoxDecoration(
          color:        bgColor,
          borderRadius: BorderRadius.circular(AppRadius.button),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(emoji, style: const TextStyle(fontSize: 13)),
          const SizedBox(width: AppSpacing.sm),
          Text(label,
              style: AppTextStyles.dark.buttonSmall.copyWith(
                  color: textColor, fontWeight: FontWeight.w700)),
          const SizedBox(width: AppSpacing.xs),
          Icon(Icons.open_in_new_rounded, color: textColor.withOpacity(0.7),
              size: AppSizes.iconXs),
        ]),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════
// AMAZON PRODUCT CARD
// ══════════════════════════════════════════════════════════

class _AmazonProductCard extends StatelessWidget {
  const _AmazonProductCard(
      {required this.product, required this.isDark, required this.onTap});
  final AmazonProduct product;
  final bool          isDark;
  final VoidCallback  onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 150,
        decoration: BoxDecoration(
          color:        isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurfaceElevated,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border:       Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.md)),
            child: Container(
              height: 150, width: double.infinity,
              color: Colors.white,
              child: Image.network(
                product.imageUrl,
                height: 150, fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Icon(Icons.checkroom_outlined,
                    color: Colors.grey.shade400, size: AppSizes.iconXl),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(product.title,
                  maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.dark.caption.copyWith(
                    color:      isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                    fontWeight: FontWeight.w500,
                  )),
              const SizedBox(height: AppSpacing.xs),
              Text(product.price,
                  style: AppTextStyles.dark.labelMedium.copyWith(
                    color:      const Color(0xFFB12704),
                    fontWeight: FontWeight.w700,
                  )),
              Row(children: [
                if (product.rating != '0') ...[
                  const Icon(Icons.star_rounded,
                      color: AppColors.starRating, size: 11),
                  const SizedBox(width: 2),
                  Text(product.rating,
                      style: AppTextStyles.dark.caption.copyWith(
                          color: AppColors.starRating, fontWeight: FontWeight.w600)),
                ],
                if (product.isPrime) ...[
                  const SizedBox(width: AppSpacing.xs),
                  const Text('Prime',
                      style: TextStyle(
                          fontSize: 9, color: Color(0xFF00A8E0),
                          fontWeight: FontWeight.w700)),
                ],
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════
// PRIORITY BADGE
// ══════════════════════════════════════════════════════════

class _PriorityBadge extends StatelessWidget {
  const _PriorityBadge({required this.priority, required this.isHigh});
  final String priority;
  final bool   isHigh;

  @override
  Widget build(BuildContext context) {
    final color = isHigh ? AppColors.error : AppColors.warning;
    final label = isHigh ? '🔴  Must Have' : '🟡  Recommended';
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color:        color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(AppRadius.full),
        border:       Border.all(color: color.withOpacity(0.4)),
      ),
      child: Text(label, style: AppTextStyles.dark.badge.copyWith(color: color)),
    );
  }
}

// ══════════════════════════════════════════════════════════
// DATA MODELS
// ══════════════════════════════════════════════════════════

class _OutfitResult {
  _OutfitResult({
    required this.id,
    required this.items,
    required this.score,
    required this.style,
    this.shoeOptions = const [],
    this.scoreBreakdown = const {},
    // ignore: unused_element_parameter
    this.isSaved = false,
  });

  final String                id;
  final List<_OutfitItem>     items;
  final double                score;
  final String                style;
  final List<_ShoeOption>     shoeOptions;
  final Map<String, dynamic>  scoreBreakdown;
  bool                        isSaved;

  static const _styleNames = {
    'Casual':     'Casual Look',
    'Formal':     'Smart Look',
    'Sporty':     'Active Look',
    'Streetwear': 'Street Style',
    'Bohemian':   'Boho Look',
    'Minimalist': 'Minimal Look',
  };

  String get displayName => _styleNames[style] ?? '$style Outfit';

  factory _OutfitResult.fromMap(Map<String, dynamic> map) {
    final rawItems       = map['items']        as List? ?? [];
    final rawShoeOptions = map['shoe_options'] as List? ?? [];
    return _OutfitResult(
      id:    map['id']    as String? ?? '',
      score: (map['score'] as num?)?.toDouble() ?? 0.0,
      style: map['style'] as String? ?? 'Casual',
      items: rawItems
          .map((e) => _OutfitItem.fromMap(e as Map<String, dynamic>))
          .toList(),
      shoeOptions: rawShoeOptions
          .map((e) => _ShoeOption.fromMap(e as Map<String, dynamic>))
          .toList(),
      scoreBreakdown: Map<String, dynamic>.from(
          map['score_breakdown'] as Map? ?? {}),
    );
  }
}

/// Desired display order: Top → Bottom → Shoes → Jacket → Accessories
const _kCategoryOrder = ['Tops', 'Bottoms', 'Shoes', 'Jackets'];

int _categoryRank(String category) {
  final idx = _kCategoryOrder.indexOf(category);
  return idx >= 0 ? idx : _kCategoryOrder.length; // accessories land at the end
}

List<_OutfitItem> _sortedItems(List<_OutfitItem> items) =>
    [...items]..sort((a, b) => _categoryRank(a.category).compareTo(_categoryRank(b.category)));

class _OutfitItem {
  const _OutfitItem({
    required this.id,
    required this.category,
    required this.name,
    required this.color,
    required this.imageUrl,
    this.style = '',
  });

  final String id;
  final String category;
  final String name;
  final String color;
  final String imageUrl;
  final String style;

  factory _OutfitItem.fromMap(Map<String, dynamic> map) => _OutfitItem(
    id:       map['id']        as String? ?? '',
    category: map['category']  as String? ?? '',
    name:     map['name']      as String? ?? '',
    color:    map['color']     as String? ?? '',
    imageUrl: map['image_url'] as String? ?? '',
    style:    map['style']     as String? ?? '',
  );
}

// ── Shoe option returned by the backend shoe-selector feature ──────────────
class _ShoeOption {
  const _ShoeOption({
    required this.id,
    required this.name,
    required this.color,
    required this.imageUrl,
    required this.score,
    this.scoreBreakdown = const {},
  });

  final String id;
  final String name;
  final String color;
  final String imageUrl;
  final double score;
  final Map<String, dynamic> scoreBreakdown;

  factory _ShoeOption.fromMap(Map<String, dynamic> map) => _ShoeOption(
    id:             map['id']        as String? ?? '',
    name:           map['name']      as String? ?? '',
    color:          map['color']     as String? ?? '',
    imageUrl:       map['image_url'] as String? ?? '',
    score:          (map['score']    as num?)?.toDouble() ?? 0.0,
    scoreBreakdown: Map<String, dynamic>.from(
                      map['score_breakdown'] as Map? ?? {}),
  );

  /// Convert to a lightweight _OutfitItem for use with _ItemThumbnail.
  _OutfitItem toOutfitItem() => _OutfitItem(
    id:       id,
    category: 'Shoes',
    name:     name,
    color:    color,
    imageUrl: imageUrl,
  );
}

// ══════════════════════════════════════════════════════════
// OUTFIT DETAIL SHEET
// ══════════════════════════════════════════════════════════

class _OutfitDetailSheet extends StatefulWidget {
  const _OutfitDetailSheet({
    required this.outfit,
    required this.isDark,
    required this.onSave,
    required this.onDislike,
    required this.onTryOn,
  });

  final _OutfitResult      outfit;
  final bool               isDark;
  final void Function(int) onSave;
  final VoidCallback       onDislike;
  final VoidCallback       onTryOn;

  @override
  State<_OutfitDetailSheet> createState() => _OutfitDetailSheetState();
}

class _OutfitDetailSheetState extends State<_OutfitDetailSheet> {
  int _selectedShoeIndex = 0;

  /// Calls the parent save/unsave toggle then rebuilds the sheet
  /// so the button reflects the new isSaved state immediately.
  void _handleSave() {
    widget.onSave(_selectedShoeIndex);
    if (mounted) setState(() {});
  }

  static const Map<String, List<String>> _occasions = {
    'Casual':     ['Everyday wear', 'Weekend', 'Coffee shop', 'Casual outing'],
    'Formal':     ['Office', 'Business meeting', 'Dinner out', 'Smart casual'],
    'Sporty':     ['Gym', 'Sports activity', 'Outdoor', 'Active day'],
    'Streetwear': ['City walk', 'Social event', 'Night out', 'Creative setting'],
    'Bohemian':   ['Festival', 'Weekend', 'Artsy venue', 'Casual outing'],
    'Minimalist': ['Office', 'Everyday wear', 'Gallery', 'Clean aesthetic'],
  };

  double get _effectiveScore {
    final opts = widget.outfit.shoeOptions;
    if (opts.isEmpty) return widget.outfit.score;
    return opts[_selectedShoeIndex.clamp(0, opts.length - 1)].score;
  }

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
            _buildShoeSelector(),
            _buildOccasions(),
            _buildActions(),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // ── Header: drag handle + outfit name + score badge ──────────────────────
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
                color: widget.isDark ? AppColors.darkBorder : AppColors.lightBorder,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          // Name + score badge
          Row(children: [
            Expanded(
              child: Text(
                widget.outfit.displayName,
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
          // Chips row
          Row(children: [
            _styleChip(widget.outfit.style),
            const SizedBox(width: AppSpacing.sm),
            _infoChip('${widget.outfit.items.length} items'),
          ]),
        ],
      ),
    );
  }

  // ── Items list ────────────────────────────────────────────────────────────
  Widget _buildItemsList() {
    final opts        = widget.outfit.shoeOptions;
    final nonShoe     = widget.outfit.items
        .where((i) => i.category != 'Shoes')
        .toList();
    _OutfitItem? shoe;
    if (opts.isNotEmpty) {
      shoe = opts[_selectedShoeIndex.clamp(0, opts.length - 1)].toOutfitItem();
    } else {
      final m = widget.outfit.items.where((i) => i.category == 'Shoes');
      shoe    = m.isEmpty ? null : m.first;
    }

    final allItems = _sortedItems([...nonShoe, if (shoe != null) shoe]);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Outfit Items'),
          const SizedBox(height: AppSpacing.md),
          ...allItems.map(_buildItemRow),
          const SizedBox(height: AppSpacing.sm),
        ],
      ),
    );
  }

  Widget _buildItemRow(_OutfitItem item) {
    final tileColor = _itemColor(item.category);
    final icon      = _itemIcon(item.category);

    // Look up wardrobe item to enable navigation
    final ap = context.read<AppStateProvider>();
    WardrobeItemModel? wardrobeItem;
    if (item.id.isNotEmpty) {
      try {
        wardrobeItem = ap.wardrobe.firstWhere((w) => w.id == item.id);
      } catch (_) {
        wardrobeItem = null;
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: wardrobeItem != null
            ? () => AppRoutes.push(context, AppRoutes.addClothing,
                arguments: wardrobeItem)
            : null,
        child: Row(children: [
        // Image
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
                item.name.isNotEmpty ? item.name : _categoryLabel(item.category),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: widget.isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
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
                Text(
                  _categoryLabel(item.category),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: tileColor,
                  ),
                ),
              ]),
            ],
          ),
        ),
        if (wardrobeItem != null)
          Icon(
            Icons.chevron_right_rounded,
            color: widget.isDark
                ? AppColors.darkTextMuted
                : AppColors.lightTextMuted,
            size: AppSizes.iconSm,
          ),
      ]),
      ),
    );
  }

  // ── Shoe selector (same logic as card, but with item names below tiles) ──
  Widget _buildShoeSelector() {
    final opts = widget.outfit.shoeOptions;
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
                onTap: () => setState(() => _selectedShoeIndex = 0),
                child: const Row(children: [
                  Icon(Icons.refresh_rounded,
                      size: 11, color: AppColors.primaryBlue),
                  SizedBox(width: 3),
                  Text('Best',
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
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
                    onTap: () => setState(() {
                      _selectedShoeIndex = _selectedShoeIndex == i ? 0 : i;
                    }),
                    child: Column(children: [
                      AnimatedContainer(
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
                        child: _ItemThumbnail(
                          item:   opts[i].toOutfitItem(),
                          isDark: widget.isDark,
                          size:   60.0,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        width: 72,
                        child: Column(
                          children: [
                            Text(
                              opts[i].name,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: widget.isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.lightTextSecondary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                            if (opts[i].color.isNotEmpty)
                              Text(
                                opts[i].color,
                                style: TextStyle(
                                  fontSize: 9,
                                  color: widget.isDark
                                      ? AppColors.darkTextMuted
                                      : AppColors.lightTextMuted,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                              ),
                          ],
                        ),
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

  // ── Occasion chips ────────────────────────────────────────────────────────
  Widget _buildOccasions() {
    final occasions = _occasions[widget.outfit.style] ?? _occasions['Casual']!;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Perfect for'),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing:    AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: occasions.map(_occasionChip).toList(),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }

  // ── Action buttons ────────────────────────────────────────────────────────
  Widget _buildActions() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        children: [
          // ── Try On 3D — full-width prominent button ──
          GestureDetector(
            onTap: widget.onTryOn,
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

          // ── Save / Unsave + Dislike ──
          Row(children: [
            Expanded(
              child: GestureDetector(
                onTap: _handleSave,
                child: Container(
                  height: AppSizes.buttonHeightSm,
                  decoration: BoxDecoration(
                    gradient: widget.outfit.isSaved
                        ? null
                        : const LinearGradient(
                            colors: [Color(0xFFEC4899), Color(0xFFBE185D)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                    color: widget.outfit.isSaved
                        ? const Color(0xFFEC4899).withOpacity(0.12)
                        : null,
                    borderRadius: BorderRadius.circular(AppRadius.button),
                    border: widget.outfit.isSaved
                        ? Border.all(color: const Color(0xFFEC4899).withOpacity(0.5))
                        : null,
                    boxShadow: widget.outfit.isSaved
                        ? null
                        : [
                            BoxShadow(
                              color: const Color(0xFFBE185D).withOpacity(0.35),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                  ),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.favorite_rounded,
                          color: widget.outfit.isSaved
                              ? const Color(0xFFEC4899)
                              : Colors.white,
                          size: AppSizes.iconSm,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          widget.outfit.isSaved ? 'Saved Outfit' : 'Save Outfit',
                          style: AppTextStyles.dark.buttonSmall.copyWith(
                            color: widget.outfit.isSaved
                                ? const Color(0xFFEC4899)
                                : Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ]),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            GestureDetector(
              onTap: widget.onDislike,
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
                child: Icon(Icons.thumb_down_off_alt_rounded,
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

  // ── Helpers ───────────────────────────────────────────────────────────────

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 0),
    child: Text(
      text,
      style: AppTextStyles.dark.titleSmall.copyWith(
        color: widget.isDark
            ? AppColors.darkTextPrimary
            : AppColors.lightTextPrimary,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _styleChip(String style) {
    Color color;
    switch (style) {
      case 'Formal':     color = const Color(0xFF5C6BC0); break;
      case 'Sporty':     color = const Color(0xFF26A69A); break;
      case 'Streetwear': color = const Color(0xFFEF5350); break;
      case 'Bohemian':   color = const Color(0xFFAB47BC); break;
      case 'Minimalist': color = const Color(0xFF78909C); break;
      default:           color = AppColors.primaryBlue;
    }
    return Container(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md, vertical: AppSpacing.xs),
      decoration: BoxDecoration(
        color:        color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(AppRadius.full),
        border:       Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(style,
          style: AppTextStyles.dark.badge.copyWith(color: color)),
    );
  }

  Widget _infoChip(String label) => Container(
    padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md, vertical: AppSpacing.xs),
    decoration: BoxDecoration(
      color:        AppColors.primaryBlue.withOpacity(0.08),
      borderRadius: BorderRadius.circular(AppRadius.full),
      border:       Border.all(color: AppColors.primaryBlue.withOpacity(0.2)),
    ),
    child: Text(label,
        style: AppTextStyles.dark.badge.copyWith(
            color: widget.isDark
                ? AppColors.darkTextSecondary
                : AppColors.lightTextSecondary)),
  );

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

  Color    _itemColor(String category) => CategoryStyle.color(category);
  IconData _itemIcon(String category)  => CategoryStyle.icon(category);

  String _categoryLabel(String category) {
    const labels = {
      'Tops': 'Top', 'Bottoms': 'Bottom', 'Shoes': 'Shoes',
      'Jackets': 'Jacket', 'Dresses': 'Dress',
      'Watch': 'Watch', 'Ring': 'Ring', 'Bracelet': 'Bracelet',
      'Necklace': 'Necklace', 'Bag': 'Bag', 'Belt': 'Belt',
    };
    return labels[category] ?? category;
  }
}

class _MissingItem {
  const _MissingItem({
    required this.name,
    required this.category,
    required this.priority,
    required this.reason,
  });
  final String name;
  final String category;
  final String priority;
  final String reason;

  factory _MissingItem.fromMap(Map<String, dynamic> map, String priority) =>
      _MissingItem(
        name:     map['name']     ?? '',
        category: map['category'] ?? 'Other',
        priority: priority,
        reason:   map['reason']   ?? '',
      );
}
