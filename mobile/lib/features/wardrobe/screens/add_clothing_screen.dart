import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:styleai/core/constants/app_colors.dart';
import 'package:styleai/core/constants/app_constants.dart';
import 'package:styleai/core/constants/app_text_styles.dart';
import 'package:styleai/core/routes/app_routes.dart';
import 'package:styleai/core/theme/app_theme.dart';
import 'package:styleai/models/wardrobe_item_model.dart';
import 'package:styleai/providers/app_state_provider.dart';
import 'package:styleai/services/api_service.dart';

/// StyleAI — Add / Edit Clothing Screen
/// - Picks image from camera or gallery
/// - Sends to backend → AI detects category, color, style
/// - User can edit ALL detected attributes + choose subcategory
/// - Saves item to Firebase (via backend) + AppStateProvider

// ── Subcategory options per main category, split by gender ────────────────────
const Map<String, List<String>> _kSubcategoriesMen = {
  'Tops': [
    'T-Shirt', 'Shirt', 'Polo', 'Sweater', 'Hoodie',
    'Tank Top', 'Turtleneck', 'Jersey', 'Sports Top', 'Vest',
  ],
  'Bottoms': [
    'Jeans', 'Trousers', 'Shorts', 'Sweatpants', 'Chinos',
    'Joggers', 'Tracksuit Bottoms', 'Compression Pants', 'Cargo Pants',
  ],
  'Shoes': [
    'Sneakers', 'Boots', 'Loafers', 'Sandals', 'Dress Shoes', 'Slip-ons',
    'Running Shoes', 'Football Boots', 'Basketball Shoes', 'Training Shoes',
    'Flip Flops', 'Slippers', 'Hiking Boots', 'Oxford Shoes',
  ],
  'Jackets': [
    'Blazer', 'Coat', 'Denim Jacket', 'Puffer', 'Windbreaker',
    'Cardigan', 'Leather Jacket', 'Track Jacket', 'Gilet', 'Bomber Jacket',
  ],
  'Accessories': [
    'Watch', 'Bag', 'Backpack', 'Belt', 'Necklace', 'Ring',
    'Sunglasses', 'Hat', 'Cap', 'Bracelet', 'Scarf', 'Wallet',
    'Gloves', 'Socks', 'Tie', 'Pocket Square',
  ],
};

const Map<String, List<String>> _kSubcategoriesWomen = {
  'Tops': [
    'T-Shirt', 'Shirt', 'Polo', 'Blouse', 'Sweater', 'Hoodie',
    'Tank Top', 'Crop Top', 'Turtleneck', 'Jersey', 'Sports Top',
    'Sports Bra', 'Vest',
  ],
  'Bottoms': [
    'Jeans', 'Trousers', 'Shorts', 'Skirt', 'Leggings', 'Sweatpants',
    'Chinos', 'Joggers', 'Tracksuit Bottoms', 'Compression Pants',
    'Cargo Pants', 'Mini Skirt', 'Maxi Skirt',
  ],
  'Dresses': [
    'Maxi Dress', 'Mini Dress', 'Midi Dress', 'Casual Dress',
    'Formal Dress', 'Bodycon', 'Wrap Dress', 'Sundress', 'Shirt Dress',
  ],
  'Shoes': [
    'Sneakers', 'Boots', 'Loafers', 'Sandals', 'Heels', 'Dress Shoes',
    'Slip-ons', 'Mules', 'Ballet Flats', 'Wedges', 'Platform Shoes',
    'Running Shoes', 'Training Shoes', 'Football Boots', 'Flip Flops',
    'Slippers', 'Ankle Boots', 'Knee-High Boots',
  ],
  'Jackets': [
    'Blazer', 'Coat', 'Denim Jacket', 'Puffer', 'Windbreaker',
    'Cardigan', 'Leather Jacket', 'Track Jacket', 'Gilet', 'Bomber Jacket',
    'Trench Coat',
  ],
  'Accessories': [
    'Watch', 'Bag', 'Backpack', 'Handbag', 'Clutch', 'Belt', 'Necklace',
    'Ring', 'Sunglasses', 'Hat', 'Cap', 'Bracelet', 'Scarf', 'Wallet',
    'Gloves', 'Socks', 'Earrings', 'Hairband', 'Anklet',
  ],
};

Map<String, List<String>> _subcategoriesForGender(String? gender) {
  final g = gender?.toLowerCase() ?? '';
  final isMale = g == 'male' || g == 'men' || g == 'm';
  return isMale ? _kSubcategoriesMen : _kSubcategoriesWomen;
}

const List<String> _kStyles = ['Casual', 'Formal', 'Sporty', 'Streetwear', 'Bohemian', 'Minimalist'];


class AddClothingScreen extends StatefulWidget {
  const AddClothingScreen({super.key, this.item});

  /// If non-null, the screen is in **edit** mode.
  final WardrobeItemModel? item;

  @override
  State<AddClothingScreen> createState() => _AddClothingScreenState();
}

class _AddClothingScreenState extends State<AddClothingScreen>
    with SingleTickerProviderStateMixin {
  final _formKey        = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _picker         = ImagePicker();

  File?      _imageFile;
  bool       _isAnalyzing       = false;
  bool       _isLoading         = false;
  String     _selectedCategory    = '';
  String     _selectedSubcategory = '';
  String     _selectedStyle       = '';
  String         _detectedColor       = '';
  // ignore: unused_field
  String         _detectedDescription = '';
  String         _aiConfidence        = '';
  String?        _uploadedImageUrl;
  // ignore: unused_field
  String?        _backendItemId;
  List<int>?     _detectedColorRgb;
  List<double>?  _imageEmbedding;

  bool get _isEditing  => widget.item != null;
  bool get _hasImage   => _imageFile != null || (_isEditing && widget.item!.imageUrl.isNotEmpty);
  bool get _aiAnalyzed => _detectedColor.isNotEmpty;

  late AnimationController _animController;
  late Animation<double>   _fadeAnim;
  late Animation<double>   _slideAnim;

  @override
  void initState() {
    super.initState();

    final item = widget.item;
    if (item != null) {
      _nameController.text    = item.name;
      _selectedCategory       = item.category;
      _selectedSubcategory    = item.subcategory;
      _detectedColor          = item.color;
      _detectedColorRgb       = item.colorRgb;
      _selectedStyle          = item.style.isNotEmpty    ? item.style    : 'Casual';
      _detectedDescription    = item.description;
      _uploadedImageUrl       = item.imageUrl;
    }

    _animController = AnimationController(vsync: this, duration: AppDurations.medium);
    _fadeAnim  = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _slideAnim = Tween<double>(begin: 32.0, end: 0.0).animate(
        CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic));
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────
  // PICK IMAGE + UPLOAD TO BACKEND FOR AI ANALYSIS
  // ─────────────────────────────────────────────

  Future<void> _pickImage(ImageSource source) async {
    // Respect the in-app camera preference set in Settings → Permissions.
    if (source == ImageSource.camera &&
        !context.read<AppStateProvider>().cameraEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Camera is disabled. Enable it in Settings → Permissions.',
          ),
        ),
      );
      return;
    }
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (picked == null) return;

    setState(() {
      _imageFile           = File(picked.path);
      _isAnalyzing          = true;
      _detectedColor        = '';
      _detectedDescription  = '';
      _selectedCategory     = '';
      _selectedStyle        = '';
      _aiConfidence         = '';
      _uploadedImageUrl     = null;
      _backendItemId        = null;
      _detectedColorRgb     = null;
      _imageEmbedding       = null;
      _selectedSubcategory  = '';
    });

    try {
      final appState = context.read<AppStateProvider>();
      // ignore: unused_local_variable
      final userId   = appState.user?.uid ?? 'guest';
      final gender   = appState.user?.gender ?? '';

      // Step 1: Analyze only — no Storage upload, no Firestore write
      final result = await ApiService.analyzeClothingItem(
        imageFile: _imageFile!,
        gender:    gender,
      );

      final attributes = result['attributes'] as Map<String, dynamic>? ?? {};

      if (mounted) {
        List<int>? colorRgb;
        final rawRgb = attributes['color_rgb'];
        if (rawRgb is List && rawRgb.length == 3) {
          colorRgb = [rawRgb[0] as int, rawRgb[1] as int, rawRgb[2] as int];
        }

        List<double>? embedding;
        final rawEmb = attributes['image_embedding'];
        if (rawEmb is List) {
          embedding = rawEmb.map((e) => (e as num).toDouble()).toList();
        }

        final detectedCategory    = _mapCategory(attributes['category'] as String? ?? '');
        final detectedSubcategory = attributes['subcategory'] as String? ?? '';
        final detectedStyle       = attributes['style']   as String? ?? 'Casual';

        setState(() {
          _isAnalyzing          = false;
          _uploadedImageUrl     = null; // set after Save, not after Analyze
          _detectedColor        = attributes['color'] as String? ?? '';
          _detectedColorRgb     = colorRgb;
          _imageEmbedding       = embedding;
          _detectedDescription  = result['description'] as String? ?? '';
          _selectedCategory     = detectedCategory;
          _selectedSubcategory  = _normalizeSubcategory(detectedSubcategory, detectedCategory);
          _selectedStyle        = _normalizeStyle(detectedStyle);
          _aiConfidence         = attributes['confidence'] != null
              ? '${(attributes['confidence'] * 100).toStringAsFixed(0)}%'
              : '';

          if (_detectedColor.isNotEmpty) {
            final label = _selectedSubcategory.isNotEmpty
                ? _selectedSubcategory
                : _selectedCategory;
            _nameController.text = '$_detectedColor $label';
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isAnalyzing      = false;
          _imageFile        = null;
          _uploadedImageUrl = null;
        });

        final bool isNotClothing = e is ApiException &&
            (e.statusCode == 400 || e.message.toLowerCase().contains('clothing'));
        final String title   = isNotClothing ? 'Not a Clothing Item' : 'Upload Failed';
        final Color  iconClr = isNotClothing ? AppColors.warning : AppColors.error;
        final IconData ico   = isNotClothing ? Icons.checkroom_outlined : Icons.error_outline_rounded;
        final String message = isNotClothing
            ? 'No clothing item detected.\nPlease upload a clear photo of a clothing item.'
            : (e is ApiException ? e.message : 'Upload failed. Please try again.');

        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: AppTheme.isDark(context)
                ? AppColors.darkSurface : AppColors.lightSurface,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.card)),
            title: Row(children: [
              Icon(ico, color: iconClr, size: 24),
              const SizedBox(width: 8),
              Text(title),
            ]),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Try Again',
                    style: TextStyle(color: AppColors.primaryBlue)),
              ),
            ],
          ),
        );
      }
    }
  }

  String _mapCategory(String backendCategory) {
    const map = {
      'tops':        'Tops',   'top':     'Tops',   'shirt':  'Tops',
      't-shirt':     'Tops',   'blouse':  'Tops',   'sweater':'Tops',
      'bottoms':     'Bottoms','pants':   'Bottoms','jeans':  'Bottoms',
      'skirt':       'Bottoms','dress':   'Dresses','dresses':'Dresses',
      'shoes':       'Shoes',  'shoe':    'Shoes',
      'jacket':      'Jackets','jackets': 'Jackets','coat':   'Jackets',
      'accessories': 'Accessories','accessory':'Accessories',
      'bag': 'Accessories',    'hat':     'Accessories',
    };
    return map[backendCategory.toLowerCase().trim()] ?? _selectedCategory;
  }

  String _normalizeStyle(String style) {
    final s = style.trim();
    return _kStyles.firstWhere(
      (k) => k.toLowerCase() == s.toLowerCase(),
      orElse: () => 'Casual',
    );
  }

  /// Validates AI-predicted subcategory against the valid list for the given category.
  /// Returns the predicted subcategory if valid, otherwise returns ''.
  String _normalizeSubcategory(String subcategory, String category) {
    if (subcategory.isEmpty) return '';
    final appState = context.read<AppStateProvider>();
    final gender   = appState.user?.gender ?? '';
    final options  = _subcategoriesForGender(gender)[category] ?? [];
    return options.firstWhere(
      (s) => s.toLowerCase() == subcategory.toLowerCase(),
      orElse: () => '',
    );
  }

  void _showImageSourceSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.isDark(context)
          ? AppColors.darkSurface : AppColors.lightSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 40, height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.isDark(context) ? AppColors.darkBorder : AppColors.lightBorder,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                )),
            const SizedBox(height: AppSpacing.lg),
            Text('Add Photo',
                style: AppTextStyles.dark.titleSmall.copyWith(
                  color: AppTheme.isDark(context)
                      ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)),
            const SizedBox(height: AppSpacing.lg),
            Row(children: [
              Expanded(child: _SourceBtn(
                label: 'Camera', icon: Icons.camera_alt_rounded,
                isDark: AppTheme.isDark(context),
                onTap: () { Navigator.pop(context); _pickImage(ImageSource.camera); },
              )),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: _SourceBtn(
                label: 'Gallery', icon: Icons.photo_library_rounded,
                isDark: AppTheme.isDark(context),
                onTap: () { Navigator.pop(context); _pickImage(ImageSource.gallery); },
              )),
            ]),
            const SizedBox(height: AppSpacing.md),
          ]),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // ─────────────────────────────────────────────
  // DESCRIPTION GENERATOR (mirrors backend logic)
  // ─────────────────────────────────────────────

  String _buildDescription() {
    final parts = <String>[];

    // 1. Style
    if (_selectedStyle.isNotEmpty) parts.add(_selectedStyle.toLowerCase());

    // 2. Color
    if (_detectedColor.isNotEmpty) parts.add(_detectedColor.toLowerCase());

    // 3. Gender possessive
    final gender = context.read<AppStateProvider>().user?.gender ?? '';
    final gLower = gender.toLowerCase();
    if (gLower == 'male' || gLower == 'men' || gLower == 'm') {
      parts.add("men's");
    } else if (gLower == 'female' || gLower == 'women' || gLower == 'f') {
      parts.add("women's");
    }

    // 5. Label — prefer subcategory, fall back to category
    final label = _selectedSubcategory.isNotEmpty
        ? _selectedSubcategory
        : _selectedCategory;
    parts.add(label.toLowerCase());

    if (parts.isEmpty) return '';
    final body = parts.join(' ');
    final vowels = {'a', 'e', 'i', 'o', 'u'};
    final article = vowels.contains(body[0].toLowerCase()) ? 'An' : 'A';
    return '$article $body';
  }

  // SAVE
  // ─────────────────────────────────────────────

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_hasImage) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please add a photo first')));
      return;
    }

    setState(() => _isLoading = true);

    final appState = context.read<AppStateProvider>();
    final userId   = appState.user?.uid ?? 'guest';

    // Regenerate description now that subcategory is known
    final finalDescription = _buildDescription();
    final itemName = _nameController.text.trim();

    if (_isEditing) {
      // ── EDIT MODE: update existing item ──────────────────────────────────
      final item = WardrobeItemModel(
        id:          widget.item!.id,
        name:        itemName,
        category:    _selectedCategory,
        subcategory: _selectedSubcategory,
        color:       _detectedColor,
        colorRgb:    _detectedColorRgb ?? widget.item!.colorRgb,
        style:       _selectedStyle,
        description: finalDescription,
        imageUrl:    _uploadedImageUrl ?? widget.item!.imageUrl,
        imagePath:   _imageFile?.path  ?? widget.item!.imagePath,
        createdAt:   widget.item!.createdAt,
      );

      appState.updateWardrobeItem(item);

      if (userId != 'guest') {
        try {
          await ApiService.updateWardrobeItem(
            userId: userId,
            itemId: item.id,
            data: {
              'name':        item.name,
              'category':    item.category,
              'subcategory': item.subcategory,
              'style':       item.style,
              'description': item.description,
            },
          );
        } catch (e) {
          debugPrint('[AddClothing] Failed to update item: $e');
        }
      }

      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('"$itemName" updated!'),
        backgroundColor: AppColors.success,
      ));
      AppRoutes.pop(context);
      return;
    }

    // ── NEW ITEM: save to Firestore for the first time ───────────────────
    if (userId == 'guest' || _imageFile == null) {
      // Guest mode — save locally only (no backend call)
      final item = WardrobeItemModel(
        id:          AppStateProvider.generateId(),
        name:        itemName,
        category:    _selectedCategory,
        subcategory: _selectedSubcategory,
        color:       _detectedColor,
        colorRgb:    _detectedColorRgb,
        style:       _selectedStyle,
        description: finalDescription,
        imageUrl:    '',
        imagePath:   _imageFile?.path ?? '',
        createdAt:   DateTime.now(),
      );
      appState.addWardrobeItem(item);
    } else {
      try {
        // Step 2: bg removal + Storage upload + Firestore save
        final result = await ApiService.saveClothingItem(
          userId:         userId,
          imageFile:      _imageFile!,
          name:           itemName,
          category:       _selectedCategory,
          subcategory:    _selectedSubcategory,
          color:          _detectedColor,
          colorRgb:       _detectedColorRgb,
          style:          _selectedStyle,
          description:    finalDescription,
          imageEmbedding: _imageEmbedding,
        );

        final savedItem = result['item'] as Map<String, dynamic>? ?? {};
        final remoteUrl = savedItem['image_url'] as String? ?? '';
        final item = WardrobeItemModel(
          id:          savedItem['id'] as String? ?? AppStateProvider.generateId(),
          name:        itemName,
          category:    _selectedCategory,
          subcategory: _selectedSubcategory,
          color:       _detectedColor,
          colorRgb:    _detectedColorRgb,
          style:       _selectedStyle,
          description: finalDescription,
          imageUrl:    remoteUrl,
          imagePath:   _imageFile!.path,
          createdAt:   DateTime.now(),
        );
        appState.addWardrobeItem(item);
      } catch (e) {
        debugPrint('[AddClothing] Failed to save item: $e');
        if (!mounted) return;
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed to save item: $e'),
          backgroundColor: Colors.red,
        ));
        return;
      }
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('"$itemName" added to your wardrobe!'),
      backgroundColor: AppColors.success,
    ));
    AppRoutes.pop(context);
  }

  // ─────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      body: AnimatedBuilder(
        animation: _animController,
        builder: (context, child) => Opacity(
          opacity: _fadeAnim.value,
          child: Transform.translate(offset: Offset(0, _slideAnim.value), child: child),
        ),
        child: Column(children: [
          _buildAppBar(isDark),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenHorizontal),
              child: Form(
                key: _formKey,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const SizedBox(height: AppSpacing.xl),
                  _buildAIBanner(isDark),
                  const SizedBox(height: AppSpacing.xxl),
                  _buildPhotoArea(isDark),
                  const SizedBox(height: AppSpacing.xxl),

                  // ── AI confidence + color + description (only after analysis) ──
                  if (_hasImage && _aiAnalyzed && !_isAnalyzing) ...[
                    _buildAIConfidenceBadge(isDark),
                    const SizedBox(height: AppSpacing.lg),
                    _buildColorRow(isDark),
                    if (_detectedColor.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.md),
                      _buildDescriptionCard(isDark),
                    ],
                    const SizedBox(height: AppSpacing.xxl),
                  ],

                  // ── Item name ──
                  _buildSectionLabel('Item Name', isDark),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: _nameController,
                    style: AppTextStyles.dark.bodyMedium.copyWith(
                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: AppStrings.itemNameHint,
                      prefixIcon: Icon(Icons.label_outline_rounded,
                          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                          size: AppSizes.iconSm),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter item name' : null,
                  ),
                  const SizedBox(height: AppSpacing.xxl),

                  // ── Category ──
                  _buildSectionLabel(AppStrings.category, isDark),
                  const SizedBox(height: AppSpacing.sm),
                  _buildCategorySelector(isDark),
                  const SizedBox(height: AppSpacing.xl),

                  // ── Subcategory (shown when category has options) ──
                  if (_subcategoriesForGender(context.read<AppStateProvider>().user?.gender)
                      .containsKey(_selectedCategory)) ...[
                    _buildSectionLabel('Type', isDark),
                    const SizedBox(height: AppSpacing.sm),
                    _buildSubcategorySelector(isDark),
                    const SizedBox(height: AppSpacing.xl),
                  ],

                  const SizedBox(height: AppSpacing.lg),

                  // ── Style ──
                  _buildStyleSelector(isDark),
                  const SizedBox(height: AppSpacing.xxl),

                  // ── Buttons ──
                  Row(children: [
                    Expanded(child: _buildCancelButton(isDark)),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: _buildSaveButton()),
                  ]),
                  const SizedBox(height: AppSpacing.xxl),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  // ── App bar ────────────────────────────────────────────────────────────────

  Widget _buildAppBar(bool isDark) {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + AppSpacing.sm,
        left: AppSpacing.screenHorizontal, right: AppSpacing.screenHorizontal,
        bottom: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkBackground : AppColors.lightBackground,
        border: Border(bottom: BorderSide(
            color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
            width: AppSizes.borderNormal)),
      ),
      child: Row(children: [
        GestureDetector(
          onTap: () => AppRoutes.pop(context),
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
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_isEditing ? 'Edit Clothing Item' : AppStrings.addClothingItem,
              style: AppTextStyles.dark.titleMedium.copyWith(
                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              )),
          Text(_isEditing ? 'Update your item details' : AppStrings.aiWillDetect,
              style: AppTextStyles.dark.caption.copyWith(
                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              )),
        ]),
      ]),
    );
  }

  // ── AI info banner ─────────────────────────────────────────────────────────

  Widget _buildAIBanner(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.primaryBlue.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.25)),
      ),
      child: Row(children: [
        Expanded(
          child: Text(
            'Take a photo and our AI will automatically detect the color, style and category!',
            style: AppTextStyles.dark.bodySmall.copyWith(
              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
            ),
          ),
        ),
      ]),
    );
  }

  // ── Photo area ─────────────────────────────────────────────────────────────

  Widget _buildPhotoArea(bool isDark) {
    if (_isAnalyzing) {
      return Container(
        width: double.infinity, height: 240,
        decoration: BoxDecoration(
          color: AppColors.primaryBlue.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.3)),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          SizedBox(width: 40, height: 40,
              child: CircularProgressIndicator(
                color: AppColors.primaryBlueLight, strokeWidth: 3,
                backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.2),
              )),
          const SizedBox(height: AppSpacing.lg),
          Text('AI is analyzing your item...',
              style: AppTextStyles.dark.bodyMedium.copyWith(
                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              )),
          const SizedBox(height: AppSpacing.sm),
          Text('Detecting color, style & category',
              style: AppTextStyles.dark.caption.copyWith(
                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              )),
        ]),
      );
    }

    if (_imageFile != null) {
      return Stack(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Image.file(_imageFile!, width: double.infinity, height: 280, fit: BoxFit.contain),
        ),
        Positioned(
          top: AppSpacing.md, right: AppSpacing.md,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.check_rounded, color: Colors.white, size: AppSizes.iconXs),
              const SizedBox(width: AppSpacing.xs),
              Text('Photo added',
                  style: AppTextStyles.dark.labelSmall.copyWith(color: Colors.white)),
            ]),
          ),
        ),
        Positioned(
          bottom: AppSpacing.md, right: AppSpacing.md,
          child: GestureDetector(
            onTap: _showImageSourceSheet,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
              child: const Text('Retake',
                  style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
          ),
        ),
      ]);
    }

    if (_isEditing && widget.item!.imageUrl.isNotEmpty) {
      return Stack(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Image.network(widget.item!.imageUrl,
              width: double.infinity, height: 280, fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => _emptyPhotoArea(isDark)),
        ),
        Positioned(
          bottom: AppSpacing.md, right: AppSpacing.md,
          child: GestureDetector(
            onTap: _showImageSourceSheet,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
              child: const Text('Change Photo',
                  style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
          ),
        ),
      ]);
    }

    return _emptyPhotoArea(isDark);
  }

  Widget _emptyPhotoArea(bool isDark) {
    return GestureDetector(
      onTap: _showImageSourceSheet,
      child: Container(
        width: double.infinity, height: 200,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.add_photo_alternate_outlined,
              size: AppSizes.iconXxl,
              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
          const SizedBox(height: AppSpacing.md),
          Text(AppStrings.takeOrUpload,
              style: AppTextStyles.dark.bodySmall.copyWith(
                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              )),
          const SizedBox(height: AppSpacing.lg),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _SourceBtn(label: AppStrings.camera, icon: Icons.camera_alt_rounded,
                isDark: isDark, onTap: () => _pickImage(ImageSource.camera)),
            const SizedBox(width: AppSpacing.md),
            _SourceBtn(label: AppStrings.gallery, icon: Icons.photo_library_rounded,
                isDark: isDark, onTap: () => _pickImage(ImageSource.gallery)),
          ]),
        ]),
      ),
    );
  }

  // ── AI confidence badge ────────────────────────────────────────────────────

  Widget _buildAIConfidenceBadge(bool isDark) {
    return Row(children: [
      const Icon(Icons.auto_awesome_rounded, color: AppColors.success, size: 16),
      const SizedBox(width: AppSpacing.sm),
      Text('AI detected attributes',
          style: AppTextStyles.dark.labelMedium.copyWith(color: AppColors.success)),
      if (_aiConfidence.isNotEmpty) ...[
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          child: Text('Confidence: $_aiConfidence',
              style: AppTextStyles.dark.caption.copyWith(color: AppColors.success)),
        ),
      ],
    ]);
  }

  // ── AI-generated description card ─────────────────────────────────────────

  Widget _buildDescriptionCard(bool isDark) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.success.withValues(alpha: 0.08)
            : AppColors.success.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: AppColors.success.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.description_outlined,
              color: AppColors.success, size: 15),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              _buildDescription(),
              style: AppTextStyles.dark.caption.copyWith(
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Color row (detected, read-only display) ────────────────────────────────

  Widget _buildColorRow(bool isDark) {
    return Row(children: [
      _buildSectionLabel('Color', isDark),
      const SizedBox(width: AppSpacing.md),
      if (_detectedColorRgb != null)
        Container(
          width: 18, height: 18,
          decoration: BoxDecoration(
            color: Color.fromRGBO(
                _detectedColorRgb![0], _detectedColorRgb![1], _detectedColorRgb![2], 1.0),
            shape: BoxShape.circle,
            border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
          ),
        ),
      if (_detectedColorRgb != null) const SizedBox(width: AppSpacing.sm),
      Text(_detectedColor,
          style: AppTextStyles.dark.bodyMedium.copyWith(
            color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
          )),
    ]);
  }

  // ── Style selector ─────────────────────────────────────────────────────────

  Widget _buildStyleSelector(bool isDark) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _buildSectionLabel('Style', isDark),
      const SizedBox(height: AppSpacing.sm),
      _buildChipSelector(
        options: _kStyles,
        selected: _selectedStyle,
        onSelect: (v) => setState(() => _selectedStyle = v),
        isDark: isDark,
      ),
    ]);
  }

  // ── Category selector ──────────────────────────────────────────────────────

  Widget _buildCategorySelector(bool isDark) {
    final gender = context.read<AppStateProvider>().user?.gender;
    final categories = AppStrings.wardrobeCategoriesForGender(gender)
        .where((c) => c != 'All').toList();
    return _buildChipSelector(
      options: categories,
      selected: _selectedCategory,
      onSelect: (v) => setState(() {
        _selectedCategory    = v;
        _selectedSubcategory = '';   // reset when category changes
      }),
      isDark: isDark,
    );
  }

  // ── Subcategory selector ───────────────────────────────────────────────────

  Widget _buildSubcategorySelector(bool isDark) {
    final gender  = context.read<AppStateProvider>().user?.gender;
    final options = _subcategoriesForGender(gender)[_selectedCategory] ?? [];
    return _buildChipSelector(
      options: options,
      selected: _selectedSubcategory,
      onSelect: (v) => setState(() {
        _selectedSubcategory = v;
        // Update auto-name to use subcategory instead of main category
        if (_detectedColor.isNotEmpty) {
          _nameController.text = '$_detectedColor $v';
        }
      }),
      isDark: isDark,
      allowDeselect: true,
    );
  }

  // ── Generic chip selector ──────────────────────────────────────────────────

  Widget _buildChipSelector({
    required List<String> options,
    required String selected,
    required ValueChanged<String> onSelect,
    required bool isDark,
    bool allowDeselect = false,
  }) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: options.map((opt) {
        final isActive = selected == opt;
        return GestureDetector(
          onTap: () {
            if (allowDeselect && isActive) {
              onSelect('');
            } else {
              onSelect(opt);
            }
          },
          child: AnimatedContainer(
            duration: AppDurations.fast,
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
            decoration: BoxDecoration(
              gradient: isActive ? const LinearGradient(colors: [
                AppColors.primaryBlueBright, AppColors.primaryBlueDark,
              ]) : null,
              color: isActive ? null : (isDark ? AppColors.darkSurface : AppColors.lightSurface),
              borderRadius: BorderRadius.circular(AppRadius.full),
              border: Border.all(
                color: isActive ? AppColors.primaryBlue
                    : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
              ),
              boxShadow: isActive
                  ? [BoxShadow(color: AppColors.primaryBlue.withValues(alpha: 0.3),
                      blurRadius: 8, offset: const Offset(0, 3))]
                  : null,
            ),
            child: Text(opt,
                style: AppTextStyles.dark.labelMedium.copyWith(
                  color: isActive ? Colors.white
                      : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                )),
          ),
        );
      }).toList(),
    );
  }

  // ── Section label ──────────────────────────────────────────────────────────

  Widget _buildSectionLabel(String text, bool isDark) {
    return Text(text,
        style: AppTextStyles.dark.labelLarge.copyWith(
          color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
        ));
  }

  // ── Cancel / Save buttons ──────────────────────────────────────────────────

  Widget _buildCancelButton(bool isDark) {
    return GestureDetector(
      onTap: () => AppRoutes.pop(context),
      child: Container(
        height: AppSizes.buttonHeightMd,
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(AppRadius.button),
          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        child: Center(child: Text(AppStrings.cancel,
            style: AppTextStyles.dark.button.copyWith(
              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
            ))),
      ),
    );
  }

  Widget _buildSaveButton() {
    return GestureDetector(
      onTap: (_isLoading || _isAnalyzing) ? null : _handleSave,
      child: Container(
        height: AppSizes.buttonHeightMd,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [AppColors.primaryBlueBright, AppColors.primaryBlueDark]),
          borderRadius: BorderRadius.circular(AppRadius.button),
          boxShadow: [BoxShadow(
            color: AppColors.primaryBlue.withValues(alpha: 0.4),
            blurRadius: 12, offset: const Offset(0, 4),
          )],
        ),
        child: Center(child: (_isLoading || _isAnalyzing)
            ? const SizedBox(width: 22, height: 22,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
            : Text(_isEditing ? 'Update Item' : AppStrings.saveItem,
                style: AppTextStyles.dark.button.copyWith(color: Colors.white))),
      ),
    );
  }
}

// ─────────────────────────────────────────────
class _SourceBtn extends StatelessWidget {
  const _SourceBtn({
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
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xl, vertical: AppSpacing.md),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurfaceElevated,
          borderRadius: BorderRadius.circular(AppRadius.button),
          border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon,
              color: isDark ? AppColors.primaryBlueLight : AppColors.primaryBlue,
              size: AppSizes.iconSm),
          const SizedBox(width: AppSpacing.sm),
          Text(label, style: AppTextStyles.dark.labelLarge.copyWith(
            color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
          )),
        ]),
      ),
    );
  }
}
