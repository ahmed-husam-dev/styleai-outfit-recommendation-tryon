import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:styleai/core/constants/app_colors.dart';
import 'package:styleai/core/constants/app_constants.dart';
import 'package:styleai/core/constants/app_text_styles.dart';
import 'package:styleai/core/routes/app_routes.dart';
import 'package:styleai/core/theme/app_theme.dart';
import 'package:styleai/providers/app_state_provider.dart';
import 'package:styleai/services/api_service.dart';
import 'package:styleai/services/firestore_service.dart';

class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() =>
      _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen>
    with SingleTickerProviderStateMixin {
  final _nameController = TextEditingController();
  bool   _nameEntered      = false;        // true once name field has text

  bool   _photoUploaded    = false;
  bool   _uploadingPhoto   = false;
  File?  _faceImageFile;               // picked local file
  String _faceImageUrl     = '';       // Firebase Storage URL after upload
  String _skinColor        = '';       // extracted hex skin tone
  int    _faceImageVersion = 0;        // bumped on each upload to bust cache

  // ── Body / Try-On photo ──────────────────────────────────────────────────
  bool   _bodyPhotoUploaded  = false;
  bool   _uploadingBodyPhoto = false;
  File?  _bodyImageFile;               // picked local file
  String _bodyImageUrl       = '';     // Firebase Storage URL after upload
  int    _bodyImageVersion   = 0;      // bumped on each upload to bust cache

  final  _picker           = ImagePicker();
  String _selectedGender    = 'Male';
  double _height            = AppConstants.defaultHeight;
  double _weight            = AppConstants.defaultWeight;
  String _selectedBodyShape = AppStrings.maleBodyShapes.first;
  final Set<String> _selectedStyles = {'Casual'};
  bool   _isLoading        = false;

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
    _slideAnim = Tween<double>(begin: 40.0, end: 0.0).animate(
        CurvedAnimation(
            parent: _animController, curve: Curves.easeOutCubic));
    _animController.forward();
    // Track name completion as an explicit bool — more reliable than
    // reading controller.text inside the build method.
    _nameController.addListener(() {
      final hasName = _nameController.text.trim().isNotEmpty;
      if (hasName != _nameEntered) setState(() => _nameEntered = hasName);
    });

    // Pre-fill all fields if user already has profile data
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = context.read<AppStateProvider>().user;
      if (user != null) {
        setState(() {
          if (user.name.isNotEmpty) {
            _nameController.text = user.name;
            _nameEntered = true;
          }
          if (user.gender.isNotEmpty) _selectedGender = user.gender;
          _height = user.height;
          _weight = user.weight;
          if (user.bodyShape.isNotEmpty) _selectedBodyShape = user.bodyShape;
          if (user.stylePreferences.isNotEmpty) {
            // Filter out stale values and cap at the current max
            final valid = user.stylePreferences
                .where((s) => AppStrings.styleOptions.contains(s))
                .take(AppConstants.styleMaxSelection)
                .toList();
            _selectedStyles
              ..clear()
              ..addAll(valid.isNotEmpty ? valid : [AppStrings.styleOptions.first]);
          }
          _photoUploaded = user.hasPhoto;
          if (user.faceImageUrl.isNotEmpty) _faceImageUrl = user.faceImageUrl;
          if (user.skinColor.isNotEmpty)    _skinColor    = user.skinColor;
          if (user.bodyImageUrl.isNotEmpty) {
            _bodyImageUrl      = user.bodyImageUrl;
            _bodyPhotoUploaded = true;
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickFaceImage(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source, maxWidth: 800, maxHeight: 800, imageQuality: 85);
    if (picked == null) return;

    setState(() { _faceImageFile = File(picked.path); _uploadingPhoto = true; });

    try {
      final uid = context.read<AppStateProvider>().user?.uid ?? '';
      if (uid.isNotEmpty && uid != 'guest') {
        final result = await ApiService.uploadFaceImage(
            userId: uid, imageFile: _faceImageFile!);
        final newUrl  = result['face_image_url'] as String? ?? '';
        if (newUrl.isNotEmpty && newUrl != _faceImageUrl) {
          // Evict old URL from Flutter's image cache so the new photo shows
          NetworkImage(_faceImageUrl).evict();
          PaintingBinding.instance.imageCache.clear();
          PaintingBinding.instance.imageCache.clearLiveImages();
        }
        _faceImageUrl = newUrl;
        _skinColor    = result['skin_color'] as String? ?? '';
      }
      if (mounted) {
        setState(() {
        _photoUploaded    = true;
        _uploadingPhoto   = false;
        _faceImageVersion++;   // forces Image.network widget to rebuild fresh
      });
      }
    } catch (_) {
      // Upload failed but we still keep the local file for display
      if (mounted) setState(() { _photoUploaded = true; _uploadingPhoto = false; });
    }
  }

  // ── Body / Try-On photo pick + upload ──────────────────────────────────────
  Future<void> _pickBodyImage(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source, maxWidth: 1080, maxHeight: 1920, imageQuality: 90);
    if (picked == null) return;

    setState(() { _bodyImageFile = File(picked.path); _uploadingBodyPhoto = true; });

    try {
      final uid = context.read<AppStateProvider>().user?.uid ?? '';
      if (uid.isNotEmpty && uid != 'guest') {
        final result = await ApiService.uploadBodyImage(
            userId: uid, imageFile: _bodyImageFile!);
        final newUrl = result['body_image_url'] as String? ?? '';
        if (newUrl.isNotEmpty && newUrl != _bodyImageUrl) {
          NetworkImage(_bodyImageUrl).evict();
          PaintingBinding.instance.imageCache.clear();
          PaintingBinding.instance.imageCache.clearLiveImages();
        }
        _bodyImageUrl = newUrl;
      }
      if (mounted) {
        setState(() {
        _bodyPhotoUploaded  = true;
        _uploadingBodyPhoto = false;
        _bodyImageVersion++;
        // Clear local file so the widget shows the network image
        // (which has background removed by the backend)
        _bodyImageFile = null;
      });
      }
    } catch (e) {
      // Even if upload failed keep the local file visible
      if (mounted) {
        setState(() {
        _bodyPhotoUploaded  = true;
        _uploadingBodyPhoto = false;
      });
      }
    }
  }

  Future<void> _handleContinue() async {
    if (!_photoUploaded) {
      _showSnackBar('Please upload a face photo to continue');
      return;
    }
    if (!_bodyPhotoUploaded) {
      _showSnackBar('Please upload a body photo to continue');
      return;
    }
    if (_nameController.text.trim().isEmpty) {
      _showSnackBar('Please enter your name');
      return;
    }
    if (_selectedStyles.length < AppConstants.styleMinSelection) {
      _showSnackBar(
          'Please select at least ${AppConstants.styleMinSelection} styles');
      return;
    }

    setState(() => _isLoading = true);

    // ── 1. Update in-memory provider ──────────────────────────────────────────
    final appState = context.read<AppStateProvider>();
    appState.updateProfile(
      name:             _nameController.text.trim(),
      gender:           _selectedGender,
      height:           _height,
      weight:           _weight,
      bodyShape:        _selectedBodyShape,
      stylePreferences: _selectedStyles.toList(),
      hasPhoto:         _photoUploaded,
      faceImageUrl:     _faceImageUrl,
      skinColor:        _skinColor,
      bodyImageUrl:     _bodyImageUrl,
    );

    // ── 2. Persist full profile to Firestore ──────────────────────────────────
    final uid = appState.user?.uid;
    if (uid != null && uid != 'guest') {
      try {
        // Save the complete user map so every field is written in one atomic
        // merge — uid, email, name, gender, photos, measurements, styles, etc.
        await FirestoreService.saveUserProfile(uid, appState.user!.toMap());
      } catch (e) {
        // Save failed (no connectivity, quota exceeded, etc.).
        // Tell the user and bail out — don't navigate until data is safe.
        if (!mounted) return;
        setState(() => _isLoading = false);
        _showSnackBar(
          'Could not save your profile. Please check your connection and try again.',
        );
        return;
      }
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (Navigator.canPop(context)) {
      AppRoutes.pop(context);          // Editing from profile tab — go back
    } else {
      AppRoutes.pushAndClearStack(context, AppRoutes.main); // First-time setup
    }
  }

  bool get _isEditMode => Navigator.canPop(context);

  void _toggleStyle(String style) {
    setState(() {
      if (_selectedStyles.contains(style)) {
        if (_selectedStyles.length > 1) _selectedStyles.remove(style);
      } else {
        if (_selectedStyles.length < AppConstants.styleMaxSelection) {
          _selectedStyles.add(style);
        } else {
          _showSnackBar('Max ${AppConstants.styleMaxSelection} styles allowed');
        }
      }
    });
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    // Read user email to display
    final userEmail =
        context.watch<AppStateProvider>().user?.email ?? '';

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: isDark
              ? AppColors.darkBackgroundGradient
              : AppColors.lightBackgroundGradient,
        ),
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _animController,
            builder: (context, child) => Opacity(
              opacity: _fadeAnim.value,
              child: Transform.translate(
                  offset: Offset(0, _slideAnim.value), child: child),
            ),
            child: Column(
              children: [
                _buildAppBar(isDark, userEmail),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.screenHorizontal),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: AppSpacing.xl),

                        // 1. Face Photo
                        _buildSectionHeader(AppStrings.facePhoto,
                            AppStrings.facePhotoSubtitle, isDark),
                        const SizedBox(height: AppSpacing.lg),
                        _buildPhotoUpload(isDark),

                        _buildDivider(isDark),

                        // 1b. Full-Body Try-On Photo
                        _buildSectionHeader(
                          'Try-On Body Photo',
                          'Upload a full-body front-facing photo (head to toe) for AI virtual try-on. Stand against a plain background.',
                          isDark,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _buildBodyPhotoUpload(isDark),

                        _buildDivider(isDark),

                        // 2. Name
                        _buildSectionHeader(
                            AppStrings.yourName, null, isDark),
                        const SizedBox(height: AppSpacing.lg),
                        _buildNameField(isDark),

                        _buildDivider(isDark),

                        // 3. Gender
                        _buildSectionHeader(
                            AppStrings.gender, null, isDark),
                        const SizedBox(height: AppSpacing.lg),
                        _buildGenderSelector(isDark),

                        _buildDivider(isDark),

                        // 4. Body Measurements
                        _buildSectionHeader(
                            AppStrings.bodyMeasurements,
                            AppStrings.measurementsSubtitle,
                            isDark),
                        const SizedBox(height: AppSpacing.lg),
                        _buildMeasurements(isDark),

                        _buildDivider(isDark),

                        // 5. Body Shape
                        _buildSectionHeader(
                            AppStrings.bodyShape, null, isDark),
                        const SizedBox(height: AppSpacing.lg),
                        _buildBodyShapeSelector(isDark),

                        _buildDivider(isDark),

                        // 6. Style Preferences
                        _buildSectionHeader(
                            AppStrings.stylePreferences,
                            AppStrings.styleSubtitle,
                            isDark),
                        const SizedBox(height: AppSpacing.sm),
                        _buildStyleCounter(isDark),
                        const SizedBox(height: AppSpacing.lg),
                        _buildStyleChips(isDark),

                        const SizedBox(height: AppSpacing.xxxl),
                        _buildContinueButton(),
                        const SizedBox(height: AppSpacing.xxl),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar(bool isDark, String email) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.screenHorizontal,
        vertical:   AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (_isEditMode) ...[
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
              ],
              Text(
                _isEditMode ? AppStrings.editProfile : AppStrings.completeProfile,
                style: AppTextStyles.dark.headlineSmall.copyWith(
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            _isEditMode
                ? 'Update your profile information'
                : AppStrings.profileSubtitle,
            style: AppTextStyles.dark.bodySmall.copyWith(
              color: isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary,
            ),
          ),
          // Show logged-in email
          if (email.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(children: [
              Icon(Icons.email_outlined,
                  size: AppSizes.iconXs,
                  color: isDark
                      ? AppColors.darkTextMuted
                      : AppColors.lightTextMuted),
              const SizedBox(width: AppSpacing.xs),
              Text(
                email,
                style: AppTextStyles.dark.caption.copyWith(
                  color: isDark
                      ? AppColors.darkTextMuted
                      : AppColors.lightTextMuted,
                ),
              ),
            ]),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionHeader(
      String title, String? subtitle, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: AppTextStyles.dark.titleMedium.copyWith(
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
            )),
        if (subtitle != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(subtitle,
              style: AppTextStyles.dark.bodySmall.copyWith(
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              )),
        ],
      ],
    );
  }

  Widget _buildDivider(bool isDark) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Divider(
          color: isDark ? AppColors.darkDivider : AppColors.lightDivider,
          thickness: AppSizes.divider,
        ),
      );

  Widget _buildPhotoUpload(bool isDark) {
    // Determine what to show in the circle
    Widget avatarContent;
    if (_uploadingPhoto) {
      avatarContent = const CircularProgressIndicator(
          color: AppColors.primaryBlueLight, strokeWidth: 3);
    } else if (_faceImageFile != null) {
      avatarContent = ClipOval(
        child: Image.file(_faceImageFile!, fit: BoxFit.cover,
            width: AppSizes.avatarXxl, height: AppSizes.avatarXxl));
    } else if (_faceImageUrl.isNotEmpty) {
      avatarContent = ClipOval(
        child: Image.network(
          _faceImageUrl,
          key: ValueKey('face-$_faceImageVersion'),
          fit: BoxFit.cover,
          width: AppSizes.avatarXxl,
          height: AppSizes.avatarXxl,
          errorBuilder: (_, __, ___) => Icon(Icons.person_rounded,
              size: 56, color: AppColors.primaryBlueLight),
        ),
      );
    } else {
      avatarContent = Icon(Icons.add_a_photo_outlined, size: 40,
          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted);
    }

    return Center(
      child: Column(children: [
        Stack(children: [
          AnimatedContainer(
            duration: AppDurations.normal,
            width: AppSizes.avatarXxl, height: AppSizes.avatarXxl,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
              border: Border.all(
                color: _photoUploaded ? AppColors.primaryBlue
                    : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                width: _photoUploaded ? AppSizes.borderBold : AppSizes.borderNormal,
              ),
              boxShadow: [BoxShadow(
                color: _photoUploaded
                    ? AppColors.primaryBlue.withValues(alpha: 0.3)
                    : Colors.black.withValues(alpha: 0.1),
                blurRadius: _photoUploaded ? 20 : 8,
                spreadRadius: _photoUploaded ? 4 : 0,
              )],
            ),
            child: Center(child: avatarContent),
          ),
          // ✅ Check badge — bottom-right
          if (_photoUploaded && !_uploadingPhoto)
            Positioned(
              bottom: 4, right: 4,
              child: Container(
                width: 26, height: 26,
                decoration: const BoxDecoration(
                    shape: BoxShape.circle, color: AppColors.success),
                child: const Icon(Icons.check_rounded, color: Colors.white, size: 16),
              ),
            ),
          // ✏️ Edit icon — bottom-left
          if (_photoUploaded && !_uploadingPhoto)
            Positioned(
              bottom: 4, left: 4,
              child: GestureDetector(
                onTap: () => _showPhotoSourceSheet(isDark),
                child: Container(
                  width: 26, height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurfaceElevated,
                    border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  ),
                  child: Icon(Icons.edit_rounded,
                      color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
                      size: 14),
                ),
              ),
            ),
        ]),

        const SizedBox(height: AppSpacing.lg),

        // Skin tone preview after upload
        if (_skinColor.isNotEmpty) ...[
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              width: 20, height: 20,
              decoration: BoxDecoration(
                color: _hexToColor(_skinColor),
                shape: BoxShape.circle,
                border: Border.all(color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text('Skin tone: $_skinColor',
                style: AppTextStyles.dark.caption.copyWith(
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted)),
          ]),
          const SizedBox(height: AppSpacing.md),
        ],

        if (!_photoUploaded && !_uploadingPhoto)
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _PhotoSourceButton(
                label: AppStrings.camera, icon: Icons.camera_alt_outlined,
                isDark: isDark, onTap: () => _pickFaceImage(ImageSource.camera)),
            const SizedBox(width: AppSpacing.md),
            _PhotoSourceButton(
                label: AppStrings.gallery, icon: Icons.photo_library_outlined,
                isDark: isDark, onTap: () => _pickFaceImage(ImageSource.gallery)),
          ]),
      ]),
    );
  }

  // ── Body / Try-On photo upload widget ─────────────────────────────────────
  Widget _buildBodyPhotoUpload(bool isDark) {
    Widget preview;
    if (_uploadingBodyPhoto) {
      preview = const CircularProgressIndicator(
          color: AppColors.primaryBlueLight, strokeWidth: 3);
    } else if (_bodyImageFile != null) {
      preview = ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Image.file(_bodyImageFile!,
            fit: BoxFit.contain, width: double.infinity, height: 340),
      );
    } else if (_bodyImageUrl.isNotEmpty) {
      preview = ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Image.network(
          _bodyImageUrl,
          key: ValueKey('body-$_bodyImageVersion'),
          fit: BoxFit.contain,
          width: double.infinity,
          height: 340,
          errorBuilder: (_, __, ___) => const _BodyPhotoPlaceholder(),
        ),
      );
    } else {
      preview = const _BodyPhotoPlaceholder();
    }

    return Column(children: [
      // Preview box
      GestureDetector(
        onTap: _uploadingBodyPhoto
            ? null
            : () => _showBodyPhotoSourceSheet(isDark),
        child: Container(
          width: double.infinity,
          height: 340,
          decoration: BoxDecoration(
            // White only when a photo is present — matches the bg-removed image.
            // Before upload: use the normal surface colour so it looks native.
            color: _bodyPhotoUploaded
                ? Colors.white
                : (isDark ? AppColors.darkSurface : AppColors.lightSurface),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: _bodyPhotoUploaded
                  ? AppColors.primaryBlue
                  : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
              width: _bodyPhotoUploaded ? 2 : 1,
            ),
            boxShadow: _bodyPhotoUploaded
                ? [BoxShadow(
                    color: AppColors.primaryBlue.withValues(alpha: 0.2),
                    blurRadius: 12, spreadRadius: 2)]
                : [],
          ),
          child: Stack(children: [
            SizedBox.expand(child: Center(child: preview)),
            // ✅ Checkmark — top-right
            if (_bodyPhotoUploaded && !_uploadingBodyPhoto)
              Positioned(
                top: 8, right: 8,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                      shape: BoxShape.circle, color: AppColors.success),
                  child: const Icon(Icons.check_rounded,
                      color: Colors.white, size: 16),
                ),
              ),
            // ✏️ Pen — top-left (tap to change photo)
            if (_bodyPhotoUploaded && !_uploadingBodyPhoto)
              Positioned(
                top: 10, left: 10,
                child: GestureDetector(
                  onTap: () => _showBodyPhotoSourceSheet(isDark),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.edit_rounded,
                        color: Colors.white, size: 16),
                  ),
                ),
              ),
          ]),
        ),
      ),

      const SizedBox(height: AppSpacing.md),

      // Tip row
      Row(children: [
        Icon(Icons.info_outline_rounded, size: 14,
            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
        const SizedBox(width: 6),
        Expanded(child: Text(
          'Stand straight, arms slightly away from body, neutral background.',
          style: AppTextStyles.dark.caption.copyWith(
            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
          ),
        )),
      ]),

      const SizedBox(height: AppSpacing.lg),

      if (!_bodyPhotoUploaded && !_uploadingBodyPhoto)
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _PhotoSourceButton(
              label: 'Camera',
              icon: Icons.camera_alt_outlined,
              isDark: isDark,
              onTap: () => _pickBodyImage(ImageSource.camera)),
          const SizedBox(width: AppSpacing.md),
          _PhotoSourceButton(
              label: 'Gallery',
              icon: Icons.photo_library_outlined,
              isDark: isDark,
              onTap: () => _pickBodyImage(ImageSource.gallery)),
        ]),
    ]);
  }

  void _showBodyPhotoSourceSheet(bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
      shape: const RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.card))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Update Try-On Body Photo',
                style: AppTextStyles.dark.titleSmall.copyWith(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary)),
            const SizedBox(height: AppSpacing.lg),
            Row(children: [
              Expanded(child: _PhotoSourceButton(
                  label: 'Camera',
                  icon: Icons.camera_alt_outlined,
                  isDark: isDark,
                  onTap: () {
                    Navigator.pop(context);
                    _pickBodyImage(ImageSource.camera);
                  })),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: _PhotoSourceButton(
                  label: 'Gallery',
                  icon: Icons.photo_library_outlined,
                  isDark: isDark,
                  onTap: () {
                    Navigator.pop(context);
                    _pickBodyImage(ImageSource.gallery);
                  })),
            ]),
            const SizedBox(height: AppSpacing.md),
          ]),
        ),
      ),
    );
  }

  void _showPhotoSourceSheet(bool isDark) {
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 40, height: 4,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                )),
            const SizedBox(height: AppSpacing.lg),
            Text('Update Face Photo',
                style: AppTextStyles.dark.titleSmall.copyWith(
                    color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)),
            const SizedBox(height: AppSpacing.lg),
            Row(children: [
              Expanded(child: _PhotoSourceButton(
                  label: 'Camera', icon: Icons.camera_alt_outlined, isDark: isDark,
                  onTap: () { Navigator.pop(context); _pickFaceImage(ImageSource.camera); })),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: _PhotoSourceButton(
                  label: 'Gallery', icon: Icons.photo_library_outlined, isDark: isDark,
                  onTap: () { Navigator.pop(context); _pickFaceImage(ImageSource.gallery); })),
            ]),
            const SizedBox(height: AppSpacing.md),
          ]),
        ),
      ),
    );
  }

  Color _hexToColor(String hex) {
    try {
      final h = hex.replaceAll('#', '');
      return Color(int.parse('FF$h', radix: 16));
    } catch (_) {
      return Colors.grey;
    }
  }

  Widget _buildNameField(bool isDark) {
    return TextFormField(
      controller: _nameController,
      style: AppTextStyles.dark.bodyMedium.copyWith(
        color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
      ),
      decoration: InputDecoration(
        hintText:  'e.g., Husam',
        labelText: AppStrings.yourName,
        prefixIcon: Icon(Icons.person_outline_rounded,
            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            size: AppSizes.iconSm),
      ),
    );
  }

  Widget _buildGenderSelector(bool isDark) {
    return Row(
      children: ['Male', 'Female']
          .asMap()
          .entries
          .map((e) => Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                      right: e.key < 1 ? AppSpacing.sm : 0),
                  child: _SelectableOptionButton(
                    label:    e.value,
                    isActive: _selectedGender == e.value,
                    isDark:   isDark,
                    onTap: () {
                      final newGender = e.value;
                      if (_selectedGender == newGender) return;
                      setState(() {
                        _selectedGender = newGender;
                        // Reset to first shape for the selected gender
                        _selectedBodyShape = newGender == 'Male'
                            ? AppStrings.maleBodyShapes.first
                            : AppStrings.femaleBodyShapes.first;
                      });
                    },
                  ),
                ),
              ))
          .toList(),
    );
  }

  Widget _buildMeasurements(bool isDark) {
    final isMetric = context.watch<AppStateProvider>().isMetric;
    // Display values converted to the active unit system
    final displayHeight = isMetric ? _height : _height / 2.54;  // cm → inches
    final displayWeight = isMetric ? _weight : _weight * 2.20462; // kg → lb
    final heightUnit = isMetric ? AppStrings.cm : AppStrings.ft;
    final weightUnit = isMetric ? AppStrings.kg : AppStrings.lb;
    final minH = isMetric ? AppConstants.minHeight : AppConstants.minHeight / 2.54;
    final maxH = isMetric ? AppConstants.maxHeight : AppConstants.maxHeight / 2.54;
    final minW = isMetric ? AppConstants.minWeight : AppConstants.minWeight * 2.20462;
    final maxW = isMetric ? AppConstants.maxWeight : AppConstants.maxWeight * 2.20462;

    return Column(children: [
      _SliderMeasurement(
        label:    AppStrings.height,
        value:    displayHeight.clamp(minH, maxH),
        unit:     heightUnit,
        min:      minH,
        max:      maxH,
        isDark:   isDark,
        isHeightImperial: !isMetric,
        onChanged: (v) => setState(() {
          _height = isMetric ? v : v * 2.54; // convert back to cm
        }),
      ),
      const SizedBox(height: AppSpacing.xl),
      _SliderMeasurement(
        label:    AppStrings.weight,
        value:    displayWeight.clamp(minW, maxW),
        unit:     weightUnit,
        min:      minW,
        max:      maxW,
        isDark:   isDark,
        onChanged: (v) => setState(() {
          _weight = isMetric ? v : v / 2.20462; // convert back to kg
        }),
      ),
    ]);
  }

  Widget _buildBodyShapeSelector(bool isDark) {
    final isMale  = _selectedGender == 'Male';
    final shapes  = isMale ? AppStrings.maleBodyShapes  : AppStrings.femaleBodyShapes;
    final svgMap  = isMale ? AppStrings.maleBodyShapeSvg : AppStrings.femaleBodyShapeSvg;

    return SizedBox(
      height: 140,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: shapes.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
        itemBuilder: (context, index) {
          final shape    = shapes[index];
          final isActive = _selectedBodyShape == shape;
          final svgPath  = svgMap[shape] ?? 'assets/body_shapes/rectangle.svg';
          final label    = shape == 'Inverted' ? 'Inverted\nTriangle' : shape;

          return GestureDetector(
            onTap: () => setState(() => _selectedBodyShape = shape),
            child: AnimatedContainer(
              duration: AppDurations.normal,
              width: 100,
              padding: const EdgeInsets.symmetric(
                  vertical: AppSpacing.md, horizontal: AppSpacing.sm),
              decoration: BoxDecoration(
                color: isActive
                    ? AppColors.primaryBlue.withOpacity(0.15)
                    : (isDark ? AppColors.darkSurface : AppColors.lightSurface),
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(
                  color: isActive
                      ? AppColors.primaryBlue
                      : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  width: isActive ? 2 : 1,
                ),
                boxShadow: isActive
                    ? [BoxShadow(
                        color: AppColors.primaryBlue.withOpacity(0.2),
                        blurRadius: 10, offset: const Offset(0, 4))]
                    : [],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SvgPicture.asset(
                    svgPath,
                    width: 40,
                    height: 70,
                    colorFilter: ColorFilter.mode(
                      isActive
                          ? AppColors.primaryBlue
                          : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                      BlendMode.srcIn,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.dark.labelSmall.copyWith(
                      color: isActive
                          ? AppColors.primaryBlue
                          : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 11,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildStyleCounter(bool isDark) {
    return Row(children: [
      Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md, vertical: AppSpacing.xs),
        decoration: BoxDecoration(
          color: AppColors.primaryBlue.withOpacity(0.15),
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(color: AppColors.primaryBlue.withOpacity(0.3)),
        ),
        child: Text(
          '${_selectedStyles.length} ${AppStrings.stylesSelected}',
          style: AppTextStyles.dark.labelSmall.copyWith(
            color: isDark
                ? AppColors.primaryBlueLight
                : AppColors.primaryBlue,
          ),
        ),
      ),
      const SizedBox(width: AppSpacing.sm),
      Text(
        '(${AppConstants.styleMinSelection}–${AppConstants.styleMaxSelection})',
        style: AppTextStyles.dark.caption.copyWith(
          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
        ),
      ),
    ]);
  }

  Widget _buildStyleChips(bool isDark) {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: AppStrings.styleOptions.map((style) {
        final isActive = _selectedStyles.contains(style);
        return GestureDetector(
          onTap: () => _toggleStyle(style),
          child: AnimatedContainer(
            duration: AppDurations.normal,
            padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg, vertical: AppSpacing.sm),
            decoration: BoxDecoration(
              color: isActive
                  ? AppColors.primaryBlue
                  : (isDark ? AppColors.darkChipInactive : AppColors.lightChipInactive),
              borderRadius: BorderRadius.circular(AppRadius.chip),
              border: Border.all(
                color: isActive
                    ? AppColors.primaryBlue
                    : (isDark ? AppColors.darkChipBorder : AppColors.lightChipBorder),
              ),
              boxShadow: isActive
                  ? [BoxShadow(
                      color: AppColors.primaryBlue.withOpacity(0.3),
                      blurRadius: 8, offset: const Offset(0, 3))]
                  : [],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (isActive) ...[
                const Icon(Icons.check_rounded,
                    color: Colors.white, size: AppSizes.iconXs),
                const SizedBox(width: AppSpacing.xs),
              ],
              Text(style,
                  style: AppTextStyles.dark.labelMedium.copyWith(
                    color: isActive
                        ? Colors.white
                        : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                  )),
            ]),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildContinueButton() {
    final bool canContinue =
        _photoUploaded && _bodyPhotoUploaded && _nameEntered && !_isLoading;

    // Determine which requirement message to show (priority order)
    String? requirementMsg;
    if (!_photoUploaded) {
      requirementMsg = 'Face photo is required to continue';
    } else if (!_bodyPhotoUploaded) {
      requirementMsg = 'Body photo is required to continue';
    } else if (!_nameEntered) {
      requirementMsg = 'Name is required to continue';
    }

    return Column(
      children: [
        // Warning hint for missing required field
        if (requirementMsg != null) ...[
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.info_outline_rounded,
                size: 14, color: AppColors.error),
            const SizedBox(width: 6),
            Text(
              requirementMsg,
              style: AppTextStyles.dark.caption.copyWith(
                color: AppColors.error,
                fontWeight: FontWeight.w500,
              ),
            ),
          ]),
          const SizedBox(height: AppSpacing.sm),
        ],

        GestureDetector(
          onTap: canContinue ? _handleContinue : null,
          child: AnimatedContainer(
            duration: AppDurations.normal,
            width: double.infinity,
            height: AppSizes.buttonHeightMd,
            decoration: BoxDecoration(
              gradient: canContinue
                  ? const LinearGradient(
                      colors: [AppColors.primaryBlueBright, AppColors.primaryBlueDark],
                      begin: Alignment.topLeft, end: Alignment.bottomRight,
                    )
                  : null,
              color: canContinue ? null : Colors.grey.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(AppRadius.button),
              boxShadow: canContinue
                  ? [BoxShadow(
                      color: AppColors.primaryBlue.withValues(alpha: 0.4),
                      blurRadius: 16, offset: const Offset(0, 6),
                    )]
                  : [],
            ),
            child: Center(
              child: _isLoading
                  ? const SizedBox(
                      width: 22, height: 22,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2.5))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      if (_isEditMode)
                        Icon(Icons.check_rounded,
                            color: canContinue ? Colors.white : Colors.grey,
                            size: AppSizes.iconSm),
                      if (_isEditMode) const SizedBox(width: AppSpacing.sm),
                      Text(
                        _isEditMode ? 'Save Profile' : AppStrings.continueToStyleAI,
                        style: AppTextStyles.dark.button.copyWith(
                          color: canContinue ? Colors.white : Colors.grey,
                        ),
                      ),
                      if (!_isEditMode) ...[
                        const SizedBox(width: AppSpacing.sm),
                        Icon(Icons.arrow_forward_rounded,
                            color: canContinue ? Colors.white : Colors.grey,
                            size: AppSizes.iconSm),
                      ],
                    ]),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Reusable sub-widgets ──

class _PhotoSourceButton extends StatelessWidget {
  const _PhotoSourceButton({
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
          color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
          borderRadius: BorderRadius.circular(AppRadius.button),
          border: Border.all(
              color: isDark ? AppColors.darkBorder : AppColors.lightBorder),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon,
              color: isDark ? AppColors.primaryBlueLight : AppColors.primaryBlue,
              size: AppSizes.iconSm),
          const SizedBox(width: AppSpacing.sm),
          Text(label,
              style: AppTextStyles.dark.labelLarge.copyWith(
                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
              )),
        ]),
      ),
    );
  }
}

class _SelectableOptionButton extends StatelessWidget {
  const _SelectableOptionButton({
    required this.label, required this.isActive,
    required this.isDark, required this.onTap,
  });
  final String label; final bool isActive;
  final bool isDark;  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppDurations.normal,
        height: AppSizes.buttonHeightSm,
        decoration: BoxDecoration(
          color: isActive
              ? AppColors.primaryBlue
              : (isDark ? AppColors.darkSurface : AppColors.lightSurface),
          borderRadius: BorderRadius.circular(AppRadius.button),
          border: Border.all(
            color: isActive
                ? AppColors.primaryBlue
                : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          ),
          boxShadow: isActive
              ? [BoxShadow(
                  color: AppColors.primaryBlue.withOpacity(0.3),
                  blurRadius: 8, offset: const Offset(0, 3))]
              : [],
        ),
        child: Center(
          child: Text(label,
              style: AppTextStyles.dark.labelLarge.copyWith(
                color: isActive
                    ? Colors.white
                    : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
              )),
        ),
      ),
    );
  }
}

// ── Body photo placeholder ─────────────────────────────────────────────────

class _BodyPhotoPlaceholder extends StatelessWidget {
  const _BodyPhotoPlaceholder();

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.isDark(context);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.accessibility_new_rounded,
          size: 56,
          color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted),
      const SizedBox(height: 8),
      Text('Full body photo',
          style: TextStyle(
            fontSize: 13,
            color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
          )),
    ]);
  }
}

class _SliderMeasurement extends StatelessWidget {
  const _SliderMeasurement({
    required this.label, required this.value, required this.unit,
    required this.min,   required this.max,   required this.isDark,
    required this.onChanged,
    this.isHeightImperial = false,
  });
  final String label; final double value; final String unit;
  final double min;   final double max;   final bool isDark;
  final ValueChanged<double> onChanged;
  final bool isHeightImperial;

  String _formatValue(double v) {
    if (isHeightImperial) {
      final feet = (v / 12).floor();
      final inches = (v % 12).round();
      return '$feet\'$inches"';
    }
    return '${v.toStringAsFixed(0)} $unit';
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(label,
            style: AppTextStyles.dark.labelLarge.copyWith(
              color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
            )),
        Container(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md, vertical: AppSpacing.xs),
          decoration: BoxDecoration(
            color: AppColors.primaryBlue.withOpacity(0.15),
            borderRadius: BorderRadius.circular(AppRadius.full),
            border: Border.all(color: AppColors.primaryBlue.withOpacity(0.3)),
          ),
          child: Text(
            _formatValue(value),
            style: AppTextStyles.dark.labelMedium.copyWith(
              color: isDark ? AppColors.primaryBlueLight : AppColors.primaryBlue,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ]),
      const SizedBox(height: AppSpacing.sm),
      SliderTheme(
        data: SliderTheme.of(context).copyWith(
          activeTrackColor:   AppColors.primaryBlue,
          inactiveTrackColor: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          thumbColor:         AppColors.primaryBlue,
          overlayColor:       AppColors.primaryBlue.withOpacity(0.15),
          trackHeight:        AppSizes.progressBar,
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
        ),
        child: Slider(value: value, min: min, max: max, onChanged: onChanged),
      ),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(_formatValue(min),
            style: AppTextStyles.dark.caption.copyWith(
              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            )),
        Text(_formatValue(max),
            style: AppTextStyles.dark.caption.copyWith(
              color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
            )),
      ]),
    ]);
  }
}

