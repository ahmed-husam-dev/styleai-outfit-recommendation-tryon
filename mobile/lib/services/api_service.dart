/// StyleAI — Backend API Service
///
/// Handles all HTTP communication with the FastAPI backend.
/// Base URL is read from AppConstants — update baseUrlDev in app_constants.dart.
library;

import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:styleai/core/constants/app_constants.dart';

class ApiService {
  // ── URL comes from AppApi so there is only ONE place to update it ──
  static const String _baseUrl = AppApi.baseUrlDev;

  static const Duration _timeout            = Duration(seconds: 30);
  static const Duration _weatherTimeout     = Duration(seconds: 30);
  static const Duration _uploadTimeout      = Duration(seconds: 60);
  static const Duration _recommendTimeout   = Duration(seconds: 30);
  static const Duration _eventOutfitTimeout = Duration(seconds: 120);

  // Required to bypass ngrok's browser warning page
  static const Map<String, String> _baseHeaders = {
    'Content-Type':                'application/json',
    'ngrok-skip-browser-warning':  'true',
  };

  // ─────────────────────────────────────────────
  // WARDROBE
  // ─────────────────────────────────────────────

  /// Upload a clothing image — backend recognizes it and saves to Firebase.
  /// Returns the new WardrobeItem as a Map, or throws on error.
  /// Step 1 — Analyze clothing image with AI only.
  /// Does NOT upload to Storage or save to Firestore.
  /// Returns: { attributes, description }
  static Future<Map<String, dynamic>> analyzeClothingItem({
    required File imageFile,
    String? gender,
  }) async {
    final uri = Uri.parse('$_baseUrl/wardrobe/analyze');
    final request = http.MultipartRequest('POST', uri)
      ..headers['ngrok-skip-browser-warning'] = 'true';

    if (gender != null && gender.isNotEmpty) request.fields['gender'] = gender;
    request.files.add(await http.MultipartFile.fromPath('image', imageFile.path));

    final streamedResponse = await request.send().timeout(_uploadTimeout);
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw ApiException(response.statusCode, response.body);
    }
  }

  /// Step 2 — Save clothing item: removes background, uploads to Storage,
  /// and writes to Firestore. Called only when user taps Save.
  /// Returns: { item }
  static Future<Map<String, dynamic>> saveClothingItem({
    required String userId,
    required File imageFile,
    required String name,
    required String category,
    required String subcategory,
    required String color,
    required List<int>? colorRgb,
    required String style,
    required String description,
    required List<double>? imageEmbedding,
  }) async {
    final uri = Uri.parse('$_baseUrl/wardrobe/save');
    final request = http.MultipartRequest('POST', uri)
      ..headers['ngrok-skip-browser-warning'] = 'true';

    request.fields['user_id']         = userId;
    request.fields['name']            = name;
    request.fields['category']        = category;
    request.fields['subcategory']     = subcategory;
    request.fields['color']           = color;
    request.fields['color_rgb']       = colorRgb != null ? jsonEncode(colorRgb) : '';
    request.fields['style']           = style;
    request.fields['description']     = description;
    request.fields['image_embedding'] =
        imageEmbedding != null ? jsonEncode(imageEmbedding) : '';

    // Send the original image — backend handles bg removal + Storage upload
    request.files.add(await http.MultipartFile.fromPath('image', imageFile.path));

    final streamedResponse = await request.send().timeout(_uploadTimeout);
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw ApiException(response.statusCode, response.body);
    }
  }

  /// Get all wardrobe items for a user.
  static Future<List<Map<String, dynamic>>> getWardrobe(String userId) async {
    final uri = Uri.parse('$_baseUrl/wardrobe/$userId');
    final response = await http.get(uri).timeout(_timeout);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return List<Map<String, dynamic>>.from(data['items'] ?? []);
    } else {
      throw ApiException(response.statusCode, response.body);
    }
  }

  /// Update a wardrobe item (name, category, etc.)
  static Future<void> updateWardrobeItem({
    required String userId,
    required String itemId,
    required Map<String, dynamic> data,
  }) async {
    final uri = Uri.parse('$_baseUrl/wardrobe/$userId/$itemId');
    final response = await http
        .put(
          uri,
          headers: _baseHeaders,
          body: jsonEncode(data),
        )
        .timeout(_timeout);

    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
  }

  /// Delete a wardrobe item.
  /// Pass [imageUrl] so the backend can delete the Storage file directly,
  /// bypassing the Firestore fetch (which fails when Flutter deletes the
  /// Firestore doc before the backend runs).
  static Future<void> deleteWardrobeItem(
    String userId,
    String itemId, {
    String imageUrl = '',
  }) async {
    var uri = Uri.parse('$_baseUrl/wardrobe/$userId/$itemId');
    if (imageUrl.isNotEmpty) {
      uri = uri.replace(queryParameters: {'image_url': imageUrl});
    }
    final response = await http.delete(uri).timeout(_timeout);

    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
  }

  // ─────────────────────────────────────────────
  // FACE IMAGE
  // ─────────────────────────────────────────────

  /// Upload a face image — backend stores it in Firebase Storage,
  /// extracts skin tone, and saves everything to the user's Firestore profile.
  /// Returns {face_image_url, skin_color, skin_rgb}.
  static Future<Map<String, dynamic>> uploadFaceImage({
    required String userId,
    required File imageFile,
  }) async {
    final uri = Uri.parse('$_baseUrl/users/$userId/face');
    final request = http.MultipartRequest('POST', uri)
      ..headers['ngrok-skip-browser-warning'] = 'true';

    request.files.add(await http.MultipartFile.fromPath(
      'image',
      imageFile.path,
    ));

    final streamedResponse = await request.send().timeout(_uploadTimeout);
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw ApiException(response.statusCode, response.body);
    }
  }

  /// Delete the user's face image from Firebase Storage and clear Firestore.
  static Future<void> deleteFaceImage({required String userId}) async {
    final uri = Uri.parse('$_baseUrl/users/$userId/face');
    final response = await http.delete(uri).timeout(_timeout);
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
  }

  /// Delete the user's body/try-on image from Firebase Storage and clear Firestore.
  static Future<void> deleteBodyImage({required String userId}) async {
    final uri = Uri.parse('$_baseUrl/users/$userId/body');
    final response = await http.delete(uri).timeout(_timeout);
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
  }

  /// Upload a full-body try-on photo — backend stores it in Firebase Storage
  /// and saves the URL to the user's Firestore profile under ``bodyImageUrl``.
  /// Returns {body_image_url}.
  static Future<Map<String, dynamic>> uploadBodyImage({
    required String userId,
    required File imageFile,
  }) async {
    final uri = Uri.parse('$_baseUrl/users/$userId/body');
    final request = http.MultipartRequest('POST', uri)
      ..headers['ngrok-skip-browser-warning'] = 'true';

    request.files.add(await http.MultipartFile.fromPath(
      'image',
      imageFile.path,
    ));

    final streamedResponse = await request.send().timeout(_uploadTimeout);
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw ApiException(response.statusCode, response.body);
    }
  }

  // ─────────────────────────────────────────────
  // EVENTS
  // ─────────────────────────────────────────────

  /// Create a calendar event — persists to Firestore via backend.
  /// Returns the saved event map (includes backend-generated id).
  static Future<Map<String, dynamic>> createEvent({
    required String userId,
    required Map<String, dynamic> eventData,
  }) async {
    final uri = Uri.parse('$_baseUrl/events/$userId');
    final response = await http
        .post(
          uri,
          headers: _baseHeaders,
          body: jsonEncode(eventData),
        )
        .timeout(_timeout);

    if (response.statusCode == 200 || response.statusCode == 201) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw ApiException(response.statusCode, response.body);
    }
  }

  /// Fetch all events for a user from Firestore via backend.
  static Future<List<Map<String, dynamic>>> getEvents(String userId) async {
    final uri = Uri.parse('$_baseUrl/events/$userId');
    final response = await http.get(uri).timeout(_timeout);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return List<Map<String, dynamic>>.from(data['events'] ?? []);
    } else {
      throw ApiException(response.statusCode, response.body);
    }
  }

  /// Update a calendar event.
  static Future<void> updateEvent({
    required String userId,
    required String eventId,
    required Map<String, dynamic> data,
  }) async {
    final uri = Uri.parse('$_baseUrl/events/$userId/$eventId');
    final response = await http
        .put(
          uri,
          headers: _baseHeaders,
          body: jsonEncode(data),
        )
        .timeout(_timeout);

    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
  }

  /// Delete a calendar event.
  static Future<void> deleteEvent(String userId, String eventId) async {
    final uri = Uri.parse('$_baseUrl/events/$userId/$eventId');
    final response = await http.delete(uri).timeout(_timeout);

    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
  }

  // ─────────────────────────────────────────────
  // RECOMMENDATIONS
  // ─────────────────────────────────────────────

  /// Get AI outfit recommendations for a user.
  /// Returns list of outfits with scores, event assignments, and essentials check.
  static Future<Map<String, dynamic>> getRecommendations({
    required String userId,
    Map<String, dynamic>? weather,
    List<Map<String, dynamic>>? events,
  }) async {
    final uri = Uri.parse('$_baseUrl/recommendations/outfit');
    final response = await http
        .post(
          uri,
          headers: _baseHeaders,
          body: jsonEncode({
            'user_id': userId,
            if (weather != null) 'weather': weather,
            if (events != null) 'events': events,
          }),
        )
        .timeout(_recommendTimeout);

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw ApiException(response.statusCode, response.body);
    }
  }

  /// Assign the best outfit from [wardrobeItems] to each event in [events].
  /// Uses /recommendations/event-outfits — no Firestore lookup, faster than
  /// the full /outfit endpoint.  Allows up to 2 minutes for ML inference.
  /// Returns { event_outfits: { "Event Title": { items, score, style } } }
  static Future<Map<String, dynamic>> getEventOutfits({
    required String userId,
    required List<Map<String, dynamic>> events,
    required List<Map<String, dynamic>> wardrobeItems,
    Map<String, dynamic>? weather,
    String gender = 'men',
  }) async {
    final uri = Uri.parse('$_baseUrl/recommendations/event-outfits');
    final response = await http
        .post(
          uri,
          headers: _baseHeaders,
          body: jsonEncode({
            'user_id':        userId,
            'wardrobe_items': wardrobeItems,
            'events':         events,
            'gender':         gender,
            if (weather != null) 'weather': weather,
          }),
        )
        .timeout(_eventOutfitTimeout);

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw ApiException(response.statusCode, response.body);
    }
  }

  /// Get wardrobe essentials check for a user.
  /// [stylePreferences] are matched against style-specific extra essentials
  /// (Casual | Formal | Sporty | Streetwear | Bohemian | Minimalist).
  static Future<Map<String, dynamic>> getEssentials({
    required String userId,
    String gender = 'men',
    List<Map<String, dynamic>> wardrobeItems = const [],
    List<String> stylePreferences = const [],
  }) async {
    final uri = Uri.parse('$_baseUrl/recommendations/essentials');
    final response = await http
        .post(
          uri,
          headers: _baseHeaders,
          body: jsonEncode({
            'wardrobe_items':    wardrobeItems,
            'gender':            gender,
            'style_preferences': stylePreferences,
          }),
        )
        .timeout(_timeout);

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw ApiException(response.statusCode, response.body);
    }
  }

  // ─────────────────────────────────────────────
  // WEATHER
  // ─────────────────────────────────────────────

  /// Get current weather for given coordinates.
  static Future<Map<String, dynamic>> getWeather({
    required double lat,
    required double lon,
  }) async {
    final uri = Uri.parse('$_baseUrl/weather/?lat=$lat&lon=$lon');
    final response = await http.get(uri).timeout(_weatherTimeout);

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw ApiException(response.statusCode, response.body);
    }
  }

  // ─────────────────────────────────────────────
  // USER PROFILE
  // ─────────────────────────────────────────────

  /// Get user profile from backend.
  static Future<Map<String, dynamic>> getUserProfile(String userId) async {
    final uri = Uri.parse('$_baseUrl/users/$userId/profile');
    final response = await http.get(uri).timeout(_timeout);

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw ApiException(response.statusCode, response.body);
    }
  }

  /// Update user profile on backend.
  static Future<void> updateUserProfile(
    String userId,
    Map<String, dynamic> data,
  ) async {
    final uri = Uri.parse('$_baseUrl/users/$userId/profile');
    final response = await http
        .put(
          uri,
          headers: _baseHeaders,
          body: jsonEncode(data),
        )
        .timeout(_timeout);

    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
  }

  // ─────────────────────────────────────────────
  // AMAZON SHOPPING
  // ─────────────────────────────────────────────

  /// Search Amazon for a missing wardrobe item via the backend.
  /// Returns a list of real products: title, price, image_url, url, rating.
  static Future<List<AmazonProduct>> searchAmazonProducts({
    required String itemName,
    String gender = 'men',
    int limit = 5,
  }) async {
    final uri = Uri.parse('$_baseUrl/recommendations/external').replace(
      queryParameters: {
        'item_name': itemName,
        'gender': gender,
        'limit': limit.toString(),
      },
    );

    final response = await http.get(uri).timeout(_timeout);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final products = data['products'] as List? ?? [];
      return products.map((p) => AmazonProduct.fromMap(p)).toList();
    } else {
      throw ApiException(response.statusCode, response.body);
    }
  }

  /// Fallback: build an Amazon search URL (used if API fails).
  static String amazonSearchUrl(String itemName, {String? gender}) {
    final query = gender != null
        ? Uri.encodeQueryComponent('$itemName $gender')
        : Uri.encodeQueryComponent(itemName);
    return 'https://www.amazon.com/s?k=$query&rh=n%3A7141123011';
  }

  // ─────────────────────────────────────────────
  // OUTFIT RATING
  // ─────────────────────────────────────────────

  /// Rate a custom outfit built from wardrobe items.
  /// Sends item details to the recommendation engine and returns a score.
  /// Expected response: { score: int, style: String, feedback: String }
  static Future<Map<String, dynamic>> rateCustomOutfit({
    required String userId,
    required List<Map<String, dynamic>> items,
  }) async {
    final uri = Uri.parse('$_baseUrl/recommendations/rate-outfit');
    final response = await http
        .post(
          uri,
          headers: _baseHeaders,
          body: jsonEncode({
            'user_id': userId,
            'items':   items,
          }),
        )
        .timeout(_recommendTimeout);

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw ApiException(response.statusCode, response.body);
    }
  }

  // ─────────────────────────────────────────────
  // FEEDBACK
  // ─────────────────────────────────────────────

  /// Record a like (saved) or dislike (not for me) for an outfit.
  /// Fire-and-forget — failures are swallowed silently so UI is never blocked.
  static Future<void> recordFeedback({
    required String userId,
    required List<Map<String, dynamic>> outfitItems,
    required bool liked,
  }) async {
    try {
      final uri = Uri.parse('$_baseUrl/recommendations/feedback');
      await http.post(
        uri,
        headers: _baseHeaders,
        body: jsonEncode({
          'user_id':      userId,
          'outfit_items': outfitItems,
          'liked':        liked,
        }),
      ).timeout(_timeout);
    } catch (_) {
      // Feedback is best-effort — never surface errors to the user
    }
  }

  // ─────────────────────────────────────────────
  // VIRTUAL TRY-ON
  // ─────────────────────────────────────────────

  // Submit is instant; polling uses short per-request timeouts so
  // Cloudflare's ~100 s limit is never hit.
  static const Duration _tryOnSubmitTimeout = Duration(seconds: 30);
  static const Duration _tryOnPollTimeout   = Duration(seconds: 15);
  static const Duration _tryOnPollInterval  = Duration(seconds: 5);
  static const int      _tryOnMaxPolls      = 144; // 144 × 5 s = 12 min max

  /// Poll GET /tryon/status/{jobId} until the job finishes.
  /// Tolerates up to 5 consecutive network/tunnel errors before giving up.
  static Future<Map<String, dynamic>> _pollTryOnJob(String jobId) async {
    final uri = Uri.parse('$_baseUrl/tryon/status/$jobId');
    int consecutiveErrors = 0;

    for (int i = 0; i < _tryOnMaxPolls; i++) {
      await Future.delayed(_tryOnPollInterval);
      try {
        final response = await http.get(uri).timeout(_tryOnPollTimeout);
        if (response.statusCode == 200) {
          consecutiveErrors = 0;
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          if ((data['status'] as String? ?? '') != 'processing') return data;
          continue; // still running
        }
        if (response.statusCode == 404) throw ApiException(404, response.body);
        consecutiveErrors++;
      } catch (e) {
        if (e is ApiException) rethrow;
        consecutiveErrors++;
      }
      if (consecutiveErrors >= 5) {
        throw ApiException(503, 'Lost connection to server. Please try again.');
      }
    }
    return {'status': 'timeout', 'result_url': null, 'message': 'Try-on timed out.'};
  }

  /// Generate (or re-generate) a 3D avatar for the user via Ready Player Me.
  ///
  /// Returns `{ avatar_url, avatar_id, status, message }`.
  /// When RPM_APP_ID is not set on the backend a publicly hosted demo GLB is
  /// returned so the feature is immediately testable.
  static Future<Map<String, dynamic>> generateAvatar({
    required String userId,
    String gender = 'male',
  }) async {
    final uri = Uri.parse('$_baseUrl/tryon/generate-avatar');
    final response = await http
        .post(
          uri,
          headers: _baseHeaders,
          body: jsonEncode({'user_id': userId, 'gender': gender}),
        )
        .timeout(const Duration(seconds: 30));

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw ApiException(response.statusCode, response.body);
    }
  }

  /// Fetch the stored avatar GLB URL for a user.
  ///
  /// Returns `{ avatar_url, has_avatar }`.
  /// `has_avatar` is false (and `avatar_url` is empty) when the user has
  /// not generated an avatar yet.
  static Future<Map<String, dynamic>> getAvatar({
    required String userId,
  }) async {
    final uri = Uri.parse('$_baseUrl/tryon/avatar/$userId');
    final response = await http.get(uri).timeout(_timeout);

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw ApiException(response.statusCode, response.body);
    }
  }

  /// Apply a clothing item to the user's profile photo via Replicate IDM-VTON.
  static Future<Map<String, dynamic>> applyTryOn({
    required String userId,
    required String garmentImageUrl,
    required String category,
    String description = '',
  }) async {
    final uri  = Uri.parse('$_baseUrl/tryon/apply');
    final body = jsonEncode({
      'user_id':           userId,
      'garment_image_url': garmentImageUrl,
      'category':          category,
      'item_description':  description,
    });
    http.Response? sub;
    Exception? lastErr;
    for (int attempt = 1; attempt <= 3; attempt++) {
      try {
        sub = await http.post(
          uri,
          headers: _baseHeaders,
          body: body,
        ).timeout(_tryOnSubmitTimeout);
        break;
      } catch (e) {
        lastErr = e is Exception ? e : Exception(e.toString());
        if (attempt < 3) await Future.delayed(const Duration(seconds: 2));
      }
    }
    if (sub == null) throw lastErr ?? Exception('Failed to submit try-on job');
    if (sub.statusCode != 200) throw ApiException(sub.statusCode, sub.body);
    final jobId = (jsonDecode(sub.body) as Map<String, dynamic>)['job_id'] as String;
    return _pollTryOnJob(jobId);
  }

  /// Apply a clothing item to the user's 3-D avatar using the GLB composer.
  ///
  /// No external API key required.
  /// Returns `{ result_glb_url, status, message }`.
  /// `status` is "success" | "error".
  /// The returned `result_glb_url` is a Firebase Storage URL that
  /// <model-viewer> can load directly.
  ///
  /// Prerequisites:
  ///   - User must have a 3-D avatar (call [generateAvatar] first).
  ///   - [garmentImageUrl] must be a publicly reachable image URL.
  static Future<Map<String, dynamic>> applyTryOn3D({
    required String userId,
    required String garmentImageUrl,
    required String category,
  }) async {
    final uri = Uri.parse('$_baseUrl/tryon/apply-3d');
    final response = await http
        .post(
          uri,
          headers: _baseHeaders,
          body: jsonEncode({
            'user_id':           userId,
            'garment_image_url': garmentImageUrl,
            'category':          category,
          }),
        )
        .timeout(_tryOnSubmitTimeout);

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw ApiException(response.statusCode, response.body);
    }
  }

  // ─────────────────────────────────────────────
  // OUTFIT TRY-ON  (IDM-VTON chained)
  // ─────────────────────────────────────────────

  /// Send a full outfit to the backend for IDM-VTON try-on.
  ///
  /// [items] is a list of maps, each with:
  ///   { 'image_url': String, 'category': String, 'description': String }
  ///
  /// Returns:
  ///   { 'result_url': String, 'card_items': List, 'status': String,
  ///     'steps_completed': int, 'message': String }
  static Future<Map<String, dynamic>> applyOutfitTryOn({
    required String userId,
    required List<Map<String, String>> items,
  }) async {
    final uri  = Uri.parse('$_baseUrl/tryon/outfit');
    final body = jsonEncode({'user_id': userId, 'items': items});
    // Retry up to 3 times — ngrok tunnels can occasionally drop the first
    // connection before the response headers arrive (transient proxy hiccup).
    http.Response? sub;
    Exception? lastErr;
    for (int attempt = 1; attempt <= 3; attempt++) {
      try {
        sub = await http.post(
          uri,
          headers: _baseHeaders,
          body: body,
        ).timeout(_tryOnSubmitTimeout);
        break; // success — stop retrying
      } catch (e) {
        lastErr = e is Exception ? e : Exception(e.toString());
        if (attempt < 3) await Future.delayed(const Duration(seconds: 2));
      }
    }
    if (sub == null) throw lastErr ?? Exception('Failed to submit try-on job');
    if (sub.statusCode != 200) throw ApiException(sub.statusCode, sub.body);
    final jobId = (jsonDecode(sub.body) as Map<String, dynamic>)['job_id'] as String;
    return _pollTryOnJob(jobId);
  }

  // ─────────────────────────────────────────────
  // HEALTH CHECK
  // ─────────────────────────────────────────────

  /// Returns true if the backend is reachable.
  static Future<bool> isBackendReachable() async {
    try {
      final uri = Uri.parse('$_baseUrl/health');
      final response = await http.get(uri).timeout(const Duration(seconds: 10));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // ─────────────────────────────────────────────
  // EMAIL AVAILABILITY CHECK
  // ─────────────────────────────────────────────

  /// Returns true if the [email] is already registered in Firebase Auth.
  /// Returns false on any network/backend error (fail-open so sign-up
  /// can still proceed and Firebase itself will catch the duplicate).
  static Future<bool> isEmailTaken(String email) async {
    try {
      final uri = Uri.parse('$_baseUrl/auth/check-email')
          .replace(queryParameters: {'email': email});
      final response = await http.get(uri).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        return body['exists'] as bool? ?? false;
      }
      return false;
    } catch (_) {
      return false; // fail-open: let Firebase reject duplicates at submit time
    }
  }

  // ─────────────────────────────────────────────
  // CONFIRMED OUTFIT (per event)
  // ─────────────────────────────────────────────

  /// Persist the confirmed outfit item IDs (and optional AI score) on the event
  /// document so the confirmed state and score survive app restarts.
  /// Pass an empty [itemIds] list to clear the confirmation.
  static Future<void> confirmEventOutfit({
    required String       userId,
    required String       eventId,
    required List<String> itemIds,
    double?               score,
  }) async {
    final uri = Uri.parse('$_baseUrl/events/$userId/$eventId/confirm-outfit');
    final response = await http.post(
      uri,
      headers: _baseHeaders,
      body: jsonEncode({
        'item_ids': itemIds,
        if (score != null) 'score': score,
      }),
    ).timeout(_timeout);
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode, response.body);
    }
  }

  // ─────────────────────────────────────────────
  // WORN OUTFIT TRACKING
  // ─────────────────────────────────────────────

  /// Log an outfit the user has confirmed they're wearing to an event.
  /// The engine will exclude this combination from suggestions for 7 days.
  /// [eventId] is the stable Firestore document ID — used so the caller can
  /// delete the previous record for this event before adding the new one,
  /// keeping exactly one worn record per event at all times.
  static Future<Map<String, dynamic>> logWornOutfit({
    required String userId,
    required String eventTitle,
    required List<String> itemIds,
    String? wornDate,
    String eventId = '',
  }) async {
    final uri = Uri.parse('$_baseUrl/users/$userId/worn-outfits');
    final response = await http.post(
      uri,
      headers: _baseHeaders,
      body: jsonEncode({
        'item_ids':    itemIds,
        'event_title': eventTitle,
        'event_id':    eventId,
        'worn_date':   wornDate ??
            DateTime.now().toIso8601String().substring(0, 10),
      }),
    ).timeout(_timeout);
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw ApiException(response.statusCode, response.body);
  }

  /// Fetch recently worn outfit records for a user (last 7 days by default).
  static Future<List<Map<String, dynamic>>> getWornOutfits(
      String userId, {int days = 7}) async {
    final uri = Uri.parse('$_baseUrl/users/$userId/worn-outfits?days=$days');
    final response = await http.get(uri).timeout(_timeout);
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return (data['worn_outfits'] as List? ?? [])
          .cast<Map<String, dynamic>>();
    }
    throw ApiException(response.statusCode, response.body);
  }

  /// Delete worn-outfit records for a user.
  /// Priority:
  ///   - [eventId] provided    → delete only records whose event_id matches
  ///   - [eventTitle] provided → delete only records whose event_title matches
  ///   - neither provided      → delete ALL worn-outfit records for the user
  ///
  /// Always prefer [eventId] — it's the stable document ID.
  static Future<int> deleteWornOutfits(
      String userId, {String? eventId, String? eventTitle}) async {
    final params = <String, String>{};
    if (eventId != null && eventId.isNotEmpty) {
      params['event_id'] = eventId;
    } else if (eventTitle != null && eventTitle.isNotEmpty) {
      params['event_title'] = eventTitle;
    }
    final uri = Uri.parse('$_baseUrl/users/$userId/worn-outfits')
        .replace(queryParameters: params.isEmpty ? null : params);
    final response = await http.delete(uri).timeout(_timeout);
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return (data['deleted'] as num?)?.toInt() ?? 0;
    }
    throw ApiException(response.statusCode, response.body);
  }
}

// ─────────────────────────────────────────────
// EXCEPTION
// ─────────────────────────────────────────────

// ─────────────────────────────────────────────
// AMAZON PRODUCT MODEL
// ─────────────────────────────────────────────

class AmazonProduct {
  final String title;
  final String price;
  final String imageUrl;
  final String url;
  final String rating;
  final String numRatings;
  final bool isPrime;

  const AmazonProduct({
    required this.title,
    required this.price,
    required this.imageUrl,
    required this.url,
    required this.rating,
    required this.numRatings,
    required this.isPrime,
  });

  factory AmazonProduct.fromMap(Map<String, dynamic> map) {
    return AmazonProduct(
      title:      map['title'] ?? '',
      price:      map['price'] ?? 'N/A',
      imageUrl:   map['image_url'] ?? '',
      url:        map['url'] ?? '',
      rating:     map['rating']?.toString() ?? '0',
      numRatings: map['num_ratings']?.toString() ?? '0',
      isPrime:    map['is_prime'] ?? false,
    );
  }
}

// ─────────────────────────────────────────────
class ApiException implements Exception {
  final int statusCode;
  final String body;

  ApiException(this.statusCode, this.body);

  String get message {
    try {
      final decoded = jsonDecode(body);
      return decoded['detail'] ?? decoded['message'] ?? 'Server error $statusCode';
    } catch (_) {
      return 'Server error $statusCode';
    }
  }

  @override
  String toString() => 'ApiException($statusCode): $message';
}
