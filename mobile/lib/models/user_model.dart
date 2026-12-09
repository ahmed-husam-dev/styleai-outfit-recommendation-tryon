/// StyleAI — User Model
/// Represents the authenticated user and their profile data.
library;

class UserModel {
  const UserModel({
    required this.uid,
    required this.email,
    this.name            = '',
    this.gender          = '',
    this.height          = 170.0,
    this.weight          = 65.0,
    this.bodyShape       = '',
    this.stylePreferences = const [],
    this.hasPhoto        = false,
    this.isGuest         = false,
    this.faceImageUrl    = '',
    this.skinColor       = '',
    this.bodyImageUrl    = '',
  });

  final String       uid;
  final String       email;
  final String       name;
  final String       gender;
  final double       height;
  final double       weight;
  final String       bodyShape;
  final List<String> stylePreferences;
  final bool         hasPhoto;
  final bool         isGuest;
  final String       faceImageUrl;   // Firebase Storage URL of face photo (headshot)
  final String       skinColor;      // Hex skin tone e.g. "#E8C4A0"
  final String       bodyImageUrl;   // Firebase Storage URL of full-body try-on photo

  /// Empty/guest user
  factory UserModel.guest() => const UserModel(
        uid:     'guest',
        email:   '',
        isGuest: true,
      );

  /// Create from registration
  factory UserModel.fromRegistration({
    required String uid,
    required String email,
  }) => UserModel(uid: uid, email: email);

  /// Copy with updated fields
  UserModel copyWith({
    String?       uid,
    String?       email,
    String?       name,
    String?       gender,
    double?       height,
    double?       weight,
    String?       bodyShape,
    List<String>? stylePreferences,
    bool?         hasPhoto,
    bool?         isGuest,
    String?       faceImageUrl,
    String?       skinColor,
    String?       bodyImageUrl,
  }) {
    return UserModel(
      uid:              uid              ?? this.uid,
      email:            email            ?? this.email,
      name:             name             ?? this.name,
      gender:           gender           ?? this.gender,
      height:           height           ?? this.height,
      weight:           weight           ?? this.weight,
      bodyShape:        bodyShape        ?? this.bodyShape,
      stylePreferences: stylePreferences ?? this.stylePreferences,
      hasPhoto:         hasPhoto         ?? this.hasPhoto,
      isGuest:          isGuest          ?? this.isGuest,
      faceImageUrl:     faceImageUrl     ?? this.faceImageUrl,
      skinColor:        skinColor        ?? this.skinColor,
      bodyImageUrl:     bodyImageUrl     ?? this.bodyImageUrl,
    );
  }

  /// Whether the profile is complete.
  /// All five conditions must be true before the app routes to main:
  ///   1. Name entered
  ///   2. Gender selected
  ///   3. Body shape selected
  ///   4. At least one style preference
  ///   5. Face photo uploaded  (hasPhoto + faceImageUrl)
  ///   6. Body photo uploaded  (bodyImageUrl)
  bool get isProfileComplete =>
      name.isNotEmpty &&
      gender.isNotEmpty &&
      bodyShape.isNotEmpty &&
      stylePreferences.isNotEmpty &&
      hasPhoto &&
      faceImageUrl.isNotEmpty &&
      bodyImageUrl.isNotEmpty;

  Map<String, dynamic> toMap() => {
        'uid':              uid,
        'email':            email,
        'name':             name,
        'gender':           gender,
        'height':           height,
        'weight':           weight,
        'bodyShape':        bodyShape,
        'stylePreferences': stylePreferences,
        'hasPhoto':         hasPhoto,
        'isGuest':          isGuest,
        'faceImageUrl':     faceImageUrl,
        'skinColor':        skinColor,
        'bodyImageUrl':     bodyImageUrl,
      };

  factory UserModel.fromMap(Map<String, dynamic> map) => UserModel(
        uid:              map['uid']              ?? '',
        email:            map['email']            ?? '',
        name:             map['name']             ?? '',
        gender:           map['gender']           ?? '',
        height:           (map['height']          ?? 170.0).toDouble(),
        weight:           (map['weight']          ?? 65.0).toDouble(),
        bodyShape:        map['bodyShape']        ?? '',
        stylePreferences: List<String>.from(map['stylePreferences'] ?? []),
        hasPhoto:         map['hasPhoto']         ?? map['has_photo'] ?? false,
        isGuest:          map['isGuest']          ?? false,
        faceImageUrl:     map['faceImageUrl']     ?? map['face_image_url'] ?? '',
        skinColor:        map['skinColor']        ?? map['skin_color'] ?? '',
        bodyImageUrl:     map['bodyImageUrl']     ?? map['body_image_url'] ?? '',
      );

  @override
  String toString() =>
      'UserModel(uid: $uid, name: $name, email: $email)';
}