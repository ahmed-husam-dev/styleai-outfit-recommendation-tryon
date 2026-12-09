/// StyleAI — App Constants
/// All constant values used across the application.
/// Includes spacing, sizing, border radius, strings, durations, and more.
library;

// ─────────────────────────────────────────────
// 📐 SPACING
// ─────────────────────────────────────────────
class AppSpacing {
  AppSpacing._();

  static const double xs   = 4.0;
  static const double sm   = 8.0;
  static const double md   = 12.0;
  static const double lg   = 16.0;
  static const double xl   = 20.0;
  static const double xxl  = 24.0;
  static const double xxxl = 32.0;
  static const double huge = 48.0;
  static const double giant= 64.0;

  // Screen horizontal padding
  static const double screenHorizontal = 20.0;

  // Screen vertical padding
  static const double screenVertical = 24.0;

  // Card internal padding
  static const double cardPadding = 16.0;

  // Bottom nav bar height
  static const double navBarHeight = 58.0;

  // Top app bar height
  static const double appBarHeight = 56.0;

  // Section gap (between major sections)
  static const double sectionGap = 28.0;

  // Item gap (between list items)
  static const double itemGap = 12.0;

  // Chip/tag gap
  static const double chipGap = 8.0;
}

// ─────────────────────────────────────────────
// 🔵 BORDER RADIUS
// ─────────────────────────────────────────────
class AppRadius {
  AppRadius._();

  static const double xs   = 4.0;
  static const double sm   = 8.0;
  static const double md   = 12.0;
  static const double lg   = 16.0;
  static const double xl   = 20.0;
  static const double xxl  = 24.0;
  static const double full = 100.0; // pill shape

  // Card radius
  static const double card     = 16.0;

  // Button radius
  static const double button   = 12.0;

  // Input field radius
  static const double input    = 12.0;

  // Chip/badge radius
  static const double chip     = 20.0;

  // Bottom sheet radius
  static const double sheet    = 24.0;

  // Dialog radius
  static const double dialog   = 20.0;

  // Avatar / profile image
  static const double avatar   = 100.0;

  // Wardrobe item card
  static const double wardrobeCard = 12.0;

  // Image thumbnail
  static const double thumbnail = 8.0;
}

// ─────────────────────────────────────────────
// 📏 SIZES
// ─────────────────────────────────────────────
class AppSizes {
  AppSizes._();

  // Icons
  static const double iconXs   = 14.0;
  static const double iconSm   = 18.0;
  static const double iconMd   = 22.0;
  static const double iconLg   = 28.0;
  static const double iconXl   = 36.0;
  static const double iconXxl  = 48.0;

  // Avatars / profile pictures
  static const double avatarSm  = 32.0;
  static const double avatarMd  = 48.0;
  static const double avatarLg  = 72.0;
  static const double avatarXl  = 100.0;
  static const double avatarXxl = 120.0;

  // Logo icon container
  static const double logoContainer = 110.0;
  static const double logoIcon      = 52.0;

  // Button heights
  static const double buttonHeightSm = 36.0;
  static const double buttonHeightMd = 48.0;
  static const double buttonHeightLg = 56.0;

  // Input field height
  static const double inputHeight = 52.0;

  // Bottom nav bar height
  static const double navBarHeight = 58.0;

  // Onboarding illustration size
  static const double onboardingIcon = 80.0;

  // Wardrobe item card
  static const double wardrobeCardWidth  = 160.0;
  static const double wardrobeCardHeight = 200.0;

  // Wardrobe grid item
  static const double wardrobeGridItem = 100.0;

  // Discover card
  static const double discoverCardHeight = 140.0;

  // Event card
  static const double eventCardHeight = 120.0;

  // Outfit recommendation card
  static const double outfitCardHeight = 180.0;

  // Border widths
  static const double borderThin   = 0.5;
  static const double borderNormal = 1.0;
  static const double borderThick  = 1.5;
  static const double borderBold   = 2.0;

  // Divider thickness
  static const double divider = 1.0;

  // Chip height
  static const double chipHeight = 32.0;

  // Badge height
  static const double badgeHeight = 20.0;

  // Progress bar height
  static const double progressBar = 4.0;

  // Calendar day cell
  static const double calendarCell = 36.0;
}

// ─────────────────────────────────────────────
// ⏱️ DURATIONS (Animations)
// ─────────────────────────────────────────────
class AppDurations {
  AppDurations._();

  static const Duration instant    = Duration(milliseconds: 100);
  static const Duration fast       = Duration(milliseconds: 200);
  static const Duration normal     = Duration(milliseconds: 300);
  static const Duration medium     = Duration(milliseconds: 500);
  static const Duration slow       = Duration(milliseconds: 700);
  static const Duration verySlow   = Duration(milliseconds: 900);

  // Splash screen delays
  static const Duration splashLogo = Duration(milliseconds: 200);
  static const Duration splashText = Duration(milliseconds: 700);
  static const Duration splashNavigate = Duration(milliseconds: 2800);

  // Page transition
  static const Duration pageTransition = Duration(milliseconds: 350);

  // Snackbar display
  static const Duration snackbar = Duration(seconds: 3);

  // Theme switch
  static const Duration themeSwitch = Duration(milliseconds: 300);

  // Shimmer animation cycle
  static const Duration shimmer = Duration(milliseconds: 1500);

  // Glow pulse (splash)
  static const Duration glowPulse = Duration(milliseconds: 2000);

  // Orbit animation (splash)
  static const Duration orbit = Duration(milliseconds: 8000);
}

// ─────────────────────────────────────────────
// 🔡 APP STRINGS
// ─────────────────────────────────────────────
class AppStrings {
  AppStrings._();

  // App
  static const String appName       = 'StyleAI';
  static const String appTagline    = 'Your AI Outfit Planner & Virtual Try-On Assistant';
  static const String appSubtitle   = 'AI • Fashion • Style';
  static const String appVersion    = '1.0.0';

  // Onboarding
  static const String onboarding1Title    = 'Digitize Your Wardrobe';
  static const String onboarding1Subtitle =
      'Capture your clothing items with your camera and build your digital closet instantly';

  static const String onboarding2Title    = 'Try On Any Outfit with AI';
  static const String onboarding2Subtitle =
      'Upload a full-body photo and instantly see how any clothing item looks on you — no fitting room needed';

  static const String onboarding3Title    = 'Plan Outfits for All Your Daily Events';
  static const String onboarding3Subtitle =
      'Add unlimited events to your calendar and get AI-curated outfits for each occasion';

  static const String onboarding4Title    = 'AI-Powered Multi-Event Outfit Planning';
  static const String onboarding4Subtitle =
      'Our AI analyzes weather, formality, and your style to suggest perfect outfits for every event';

  // Onboarding buttons
  static const String next       = 'Next';
  static const String skip       = 'Skip';
  static const String back       = 'Back';
  static const String getStarted = 'Get Started';

  // Auth
  static const String welcomeTitle     = 'Welcome to StyleAI';
  static const String signInSubtitle   = 'Sign in to continue';
  static const String signUpSubtitle   = 'Create your account';
  static const String signIn           = 'Sign In';
  static const String signUp           = 'Sign Up';
  static const String createAccount   = 'Create Account';
  static const String continueGuest   = 'Continue as Guest';
  static const String emailHint        = 'you@example.com';
  static const String passwordHint     = '••••••••';
  static const String confirmPassword  = 'Confirm Password';
  static const String forgotPassword   = 'Forgot Password?';
  static const String noAccount        = "Don't have an account? Sign up";
  static const String haveAccount      = 'Already have an account? Sign in';
  static const String logout           = 'Logout';

  // Profile
  static const String completeProfile     = 'Complete Your Profile';
  static const String profileSubtitle     =
      'Tell us about yourself for personalized style recommendations';
  static const String continueToStyleAI   = 'Continue to StyleAI';
  static const String facePhoto           = 'Face Photo';
  static const String facePhotoSubtitle   =
      'Upload a clear photo of your face for your profile';
  static const String photoUploaded       = 'Photo uploaded!';
  static const String uploadDifferent     = 'Upload Different Photo';
  static const String yourName            = 'Your Name';
  static const String gender              = 'Gender';
  static const String female              = 'Female';
  static const String male                = 'Male';
  static const String other               = 'Other';
  static const String bodyMeasurements    = 'Body Measurements';
  static const String measurementsSubtitle =
      'Adjust for accurate outfit recommendations';
  static const String height              = 'Height';
  static const String weight              = 'Weight';
  static const String bodyShape           = 'Body Shape';
  static const String stylePreferences    = 'Style Preferences';
  static const String styleSubtitle       =
      'Select 1-3 styles that best describe your fashion taste';
  static const String stylesSelected      = 'styles selected';
  static const String editProfile         = 'Edit Profile';
  static const String updateProfile       = 'Update your personal information';

  // Body shapes
  static const List<String> bodyShapes = [
    'Hourglass', 'Pear', 'Apple', 'Rectangle', 'Inverted'
  ];
  static const List<String> femaleBodyShapes = [
    'Hourglass', 'Pear', 'Apple', 'Rectangle', 'Inverted'
  ];
  static const List<String> maleBodyShapes = [
    'Rectangle', 'V-Shape', 'Oval', 'Triangle', 'Athletic'
  ];
  static const Map<String, String> maleBodyShapeSvg = {
    'Rectangle': 'assets/body_shapes/male_rectangle.svg',
    'V-Shape':   'assets/body_shapes/male_vshape.svg',
    'Oval':      'assets/body_shapes/male_oval.svg',
    'Triangle':  'assets/body_shapes/male_triangle.svg',
    'Athletic':  'assets/body_shapes/male_athletic.svg',
  };
  static const Map<String, String> femaleBodyShapeSvg = {
    'Hourglass': 'assets/body_shapes/hourglass.svg',
    'Pear':      'assets/body_shapes/pear.svg',
    'Apple':     'assets/body_shapes/apple.svg',
    'Rectangle': 'assets/body_shapes/rectangle.svg',
    'Inverted':  'assets/body_shapes/inverted.svg',
  };

  // Style preferences — must match wardrobe item style tags exactly
  // (engine does exact-string matching: item.style in user.style_preferences)
  static const List<String> styleOptions = [
    'Casual', 'Formal', 'Sporty',
    'Streetwear', 'Bohemian', 'Minimalist',
  ];

  // Home
  static const String goodMorning    = 'Good Morning';
  static const String goodAfternoon  = 'Good Afternoon';
  static const String goodEvening    = 'Good Evening';
  static const String todaySchedule  = "Today's Schedule";
  static const String eventsPlanned  = 'events planned';
  static const String addEvent       = 'Add Event';
  static const String quickActions   = 'Quick Actions';
  static const String tryOn          = 'Try On';
  static const String change         = 'Change';
  static const String whyThisOutfit  = 'Why This Outfit?';
  static const String aiRecommended  = 'AI Recommended Outfit';

  // Wardrobe
  static const String myWardrobe     = 'My Wardrobe';
  static const String itemsInCollection = 'items in collection';
  static const String addItem        = 'Add Item';
  static const String filterByCategory = 'Filter by Category';
  static const String addClothingItem  = 'Add Clothing Item';
  static const String aiWillDetect     =
      'AI will detect colors & patterns';
  static const String takeOrUpload     = 'Take or upload a photo';
  static const String camera           = 'Camera';
  static const String gallery          = 'Gallery';
  static const String itemName         = 'Item Name';
  static const String itemNameHint     = 'e.g., Black Leather Jacket';
  static const String category         = 'Category';
  static const String cancel           = 'Cancel';
  static const String saveItem         = 'Save Item';

  // Wardrobe categories
  static const List<String> wardrobeCategories = [
    'All', 'Tops', 'Bottoms', 'Dresses', 'Shoes', 'Jackets', 'Accessories'
  ];

  // Base categories (without gender-specific ones)
  static const List<String> wardrobeCategoriesBase = [
    'All', 'Tops', 'Bottoms', 'Shoes', 'Jackets', 'Accessories'
  ];

  /// Returns categories based on user gender.
  /// 'Dresses' is shown for Female and Other users.
  static List<String> wardrobeCategoriesForGender(String? gender) {
    if (gender == 'Male') {
      return wardrobeCategoriesBase;
    }
    return wardrobeCategories;
  }

  // Calendar
  static const String calendar       = 'Calendar';
  static const String planEvents     = 'Plan your events & outfits';
  static const String addNewEvent    = 'Add New Event';
  static const String getAiOutfit    = 'Get AI outfit recommendations';
  static const String eventTitle     = 'Event Title';
  static const String eventTitleHint = 'e.g., Client Meeting, Yoga Class, Dinner Date';
  static const String date           = 'Date';
  static const String startTime      = 'Start Time';
  static const String endTime        = 'End Time';
  static const String eventAttributes = 'Event Attributes';
  static const String formalityLevel  = 'Formality Level';
  static const String activityLevel   = 'Physical Activity Level';
  static const String environment     = 'Environment';
  static const String dressCode       = 'Dress Code (Optional)';
  static const String dressCodeHint   = 'e.g., Black tie, Business casual';
  static const String saveEvent       = 'Save Event';

  // Virtual Try-On
  static const String virtualTryOn    = 'Virtual Try-On';
  static const String threeDPreview   = 'AI Try-On Experience';
  static const String aiOutfits       = 'AI Outfits';
  static const String customOutfit    = 'Custom Outfit';
  static const String myCustomOutfit  = 'My Custom Outfit';
  static const String selectItems     = 'Select items below';
  static const String selectedItems   = 'Selected Items';
  static const String noItemsSelected =
      'No items selected. Choose from your wardrobe below.';
  static const String yourWardrobe    = 'Your Wardrobe';
  static const String itemsInOutfit   = 'Items in This Outfit';
  static const String screenshot      = 'Screenshot';
  static const String share           = 'Share';
  static const String saveThisOutfit  = 'Save This Outfit';

  // Discover
  static const String discover        = 'Discover';
  static const String aiPowered       = 'AI-Powered Recommendations';
  static const String aiWardrobeAnalysis = 'AI Wardrobe Analysis';
  static const String personalizedForYou = 'Personalized for you';
  static const String discoverSubtitle =
      'Based on your wardrobe gaps and upcoming events, we\'ve found 7 essential items to elevate your style.';
  static const String highPriority    = 'High Priority';
  static const String mediumPriority  = 'Medium Priority';
  static const String whyRecommend    = 'Why we recommend this';
  static const String shopNow         = 'Shop Now';
  static const String high            = 'HIGH';

  // Saved Outfits
  static const String savedOutfits    = 'Saved Outfits';
  static const String curatedLooks    = 'curated looks';
  static const String tryOn3D         = 'Try On';

  // Settings
  static const String settings        = 'Settings';
  static const String customizeExp    = 'Customize your experience';
  static const String appearance      = 'Appearance';
  static const String darkMode        = 'Dark Mode';
  static const String lightTheme      = 'Light theme active';
  static const String darkTheme       = 'Dark theme active';
  static const String permissions     = 'Permissions';
  static const String notifications   = 'Notifications';
  static const String notificationsSubtitle = 'Event reminders & outfit alerts';
  static const String locationAccess  = 'Location Access';
  static const String locationSubtitle = 'Weather-based recommendations';
  static const String cameraAccess    = 'Camera Access';
  static const String cameraSubtitle  = 'Wardrobe scanning & try-on';
  static const String preferences     = 'Preferences';
  static const String measurementUnits = 'Measurement Units';
  static const String measurementSubtitle = 'Choose your preferred unit system';
  static const String metric          = 'Metric';
  static const String metricLabel     = '(cm, kg)';
  static const String imperial        = 'Imperial';
  static const String imperialLabel   = '(ft, lb)';
  static const String legal           = 'Legal & About';
  static const String privacyPolicy   = 'Privacy Policy';
  static const String privacySubtitle = 'How we protect your data';
  static const String termsOfService  = 'Terms of Service';
  static const String termsSubtitle   = 'Usage terms & conditions';
  static const String aboutStyleAI    = 'About StyleAI';

  // Quick Action labels
  static const String wardrobeItems   = 'Wardrobe Items';
  static const String suggestions     = 'suggestions';
  static const String viewFavorites   = 'View favorites';
  static const String shoppingItems   = 'Complete your wardrobe';

  // Nav bar
  static const String navHome         = 'Home';
  static const String navCalendar     = 'Calendar';
  static const String navWardrobe     = 'Wardrobe';
  static const String navTryOn        = 'Try-On';
  static const String navDiscover     = 'Discover';
  static const String navProfile      = 'Profile';

  // General
  static const String save            = 'Save';
  static const String confirm         = 'Confirm';
  static const String delete          = 'Delete';
  static const String edit            = 'Edit';
  static const String done            = 'Done';
  static const String retry           = 'Retry';
  static const String loading         = 'Loading...';
  static const String error           = 'Something went wrong';
  static const String noInternet      = 'No internet connection';
  static const String tryAgain        = 'Try Again';
  static const String items           = 'items';
  static const String outfits         = 'outfits';
  static const String events          = 'Upcoming Events';

  // Units
  static const String cm              = 'cm';
  static const String kg              = 'kg';
  static const String ft              = 'ft';
  static const String lb              = 'lb';
}

// ─────────────────────────────────────────────
// 🔢 APP NUMERIC CONSTANTS
// ─────────────────────────────────────────────
class AppConstants {
  AppConstants._();

  // Onboarding
  static const int onboardingPageCount = 4;

  // Style preferences min/max selection
  static const int styleMinSelection = 1;
  static const int styleMaxSelection = 3;

  // Profile
  static const double defaultHeight = 170.0; // cm
  static const double defaultWeight = 65.0;  // kg
  static const double minHeight     = 140.0;
  static const double maxHeight     = 220.0;
  static const double minWeight     = 40.0;
  static const double maxWeight     = 150.0;

  // AI Score max
  static const int aiScoreMax = 100;

  // Wardrobe grid cross axis count
  static const int wardrobeGridCount = 2;

  // Discover items per page
  static const int discoverPageSize = 7;

  // Max outfit items
  static const int maxOutfitItems = 6;

  // Calendar weeks to show
  static const int calendarWeeks = 6;

  // Password min length
  static const int passwordMinLength = 6;

  // Name max length
  static const int nameMaxLength = 50;

  // Splash minimum display duration (ms)
  static const int splashMinDuration = 2800;

  // Animation elevation
  static const double cardElevation = 0.0; // flat cards (we use custom shadows)

  // Opacity values
  static const double opacityDisabled  = 0.4;
  static const double opacitySubtle    = 0.6;
  static const double opacityOverlay   = 0.7;

  // Shadow blur
  static const double shadowBlurSm = 8.0;
  static const double shadowBlurMd = 16.0;
  static const double shadowBlurLg = 32.0;

  // Bottom sheet max height (fraction of screen)
  static const double sheetMaxHeight = 0.92;
  static const double sheetMidHeight = 0.6;

  // Image quality for uploads
  static const int imageQuality = 85;

  // Max image size (MB)
  static const double maxImageSizeMB = 5.0;
}

// ─────────────────────────────────────────────
// 🗂️ ASSET PATHS
// ─────────────────────────────────────────────
class AppAssets {
  AppAssets._();

  // Images
  static const String _images = 'assets/images/';
  static const String logo          = '${_images}logo.png';
  static const String logoIcon      = '${_images}logo_icon.png';
  static const String placeholder   = '${_images}placeholder.png';
  static const String avatarDefault = '${_images}avatar_default.png';
  static const String onboarding1   = '${_images}onboarding_1.png';
  static const String onboarding2   = '${_images}onboarding_2.png';
  static const String onboarding3   = '${_images}onboarding_3.png';
  static const String onboarding4   = '${_images}onboarding_4.png';
  // Icons (SVG)
  static const String _icons = 'assets/icons/';
  static const String iconWardrobe  = '${_icons}wardrobe.svg';
  static const String iconTryOn     = '${_icons}try_on.svg';
  static const String iconAvatar    = '${_icons}avatar.svg';
  static const String iconCalendar  = '${_icons}calendar.svg';
  static const String iconAI        = '${_icons}ai.svg';

  // Animations (Lottie)
  static const String _animations = 'assets/animations/';
  static const String loadingAnim  = '${_animations}loading.json';
  static const String successAnim  = '${_animations}success.json';
  static const String aiThinkAnim  = '${_animations}ai_thinking.json';
  static const String avatarAnim   = '${_animations}avatar_loading.json';
}

// ─────────────────────────────────────────────
// 🌐 API CONSTANTS
// ─────────────────────────────────────────────
class AppApi {
  AppApi._();

  // Base URLs (update with your FastAPI server URL)
  static const String baseUrlDev  = 'http://localhost:8000'; // replace with your backend or ngrok URL
  static const String baseUrlProd = 'https://your-api-domain.com';

  // Endpoints
  static const String authLogin         = '/auth/login';
  static const String authRegister      = '/auth/register';
  static const String authGuest         = '/auth/guest';
  static const String userProfile       = '/user/profile';
  static const String wardrobe          = '/wardrobe';
  static const String wardrobeItem      = '/wardrobe/item';
  static const String wardrobeAnalyze   = '/wardrobe/analyze';
  static const String outfitRecommend   = '/outfit/recommend';
  static const String outfitSave        = '/outfit/save';
  static const String events            = '/events';
  static const String discover          = '/discover';
  static const String tryOn             = '/tryon';
  static const String avatar            = '/avatar/generate';
  static const String weather           = '/weather';

  // Timeouts
  static const Duration connectTimeout  = Duration(seconds: 10);
  static const Duration receiveTimeout  = Duration(seconds: 30);
  static const Duration uploadTimeout   = Duration(seconds: 60);
}