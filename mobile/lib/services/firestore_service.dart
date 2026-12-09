/// StyleAI — Firestore Database Service
///
/// Handles reading and writing user data, wardrobe items,
/// outfits, and events from/to Cloud Firestore.
library;

import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ─────────────────────────────────────────────
  // COLLECTIONS
  // ─────────────────────────────────────────────

  static CollectionReference get _users => _db.collection('users');

  static CollectionReference _wardrobe(String userId) =>
      _users.doc(userId).collection('wardrobe');

  static CollectionReference _outfits(String userId) =>
      _users.doc(userId).collection('outfits');

  static CollectionReference _events(String userId) =>
      _users.doc(userId).collection('events');

  static CollectionReference _dislikedOutfits(String userId) =>
      _users.doc(userId).collection('disliked_outfits');

  // ─────────────────────────────────────────────
  // USER PROFILE
  // ─────────────────────────────────────────────

  /// Save or update user profile in Firestore.
  static Future<void> saveUserProfile(
    String userId,
    Map<String, dynamic> data,
  ) async {
    await _users.doc(userId).set(data, SetOptions(merge: true));
  }

  /// Get user profile from Firestore.
  /// Returns null if the user document doesn't exist yet.
  static Future<Map<String, dynamic>?> getUserProfile(String userId) async {
    final doc = await _users.doc(userId).get();
    if (!doc.exists) return null;
    return doc.data() as Map<String, dynamic>?;
  }

  // ─────────────────────────────────────────────
  // WARDROBE
  // ─────────────────────────────────────────────

  /// Get all wardrobe items for a user as a list of maps.
  static Future<List<Map<String, dynamic>>> getWardrobeItems(
    String userId,
  ) async {
    final snapshot = await _wardrobe(userId)
        .orderBy('created_at', descending: true)
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data() as Map<String, dynamic>;
      data['id'] = doc.id;
      return data;
    }).toList();
  }

  /// Save a wardrobe item returned by the backend upload endpoint.
  /// The backend already saves to Firestore — this is for local sync if needed.
  static Future<void> saveWardrobeItem(
    String userId,
    String itemId,
    Map<String, dynamic> data,
  ) async {
    await _wardrobe(userId).doc(itemId).set(data, SetOptions(merge: true));
  }

  /// Delete a wardrobe item from Firestore.
  static Future<void> deleteWardrobeItem(String userId, String itemId) async {
    await _wardrobe(userId).doc(itemId).delete();
  }

  /// Stream of wardrobe items — auto-updates UI when Firestore changes.
  static Stream<List<Map<String, dynamic>>> wardrobeStream(String userId) {
    return _wardrobe(userId)
        .orderBy('created_at', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
              final data = doc.data() as Map<String, dynamic>;
              data['id'] = doc.id;
              return data;
            }).toList());
  }

  // ─────────────────────────────────────────────
  // OUTFITS
  // ─────────────────────────────────────────────

  /// Save an outfit (AI-generated or custom).
  static Future<void> saveOutfit(
    String userId,
    String outfitId,
    Map<String, dynamic> data,
  ) async {
    await _outfits(userId).doc(outfitId).set(data, SetOptions(merge: true));
  }

  /// Get all saved outfits for a user.
  static Future<List<Map<String, dynamic>>> getSavedOutfits(
    String userId,
  ) async {
    final snapshot = await _outfits(userId)
        .where('isSaved', isEqualTo: true)
        .get();

    final docs = snapshot.docs.map((doc) {
      final data = doc.data() as Map<String, dynamic>;
      data['id'] = doc.id;
      return data;
    }).toList();

    // Sort client-side to avoid composite index requirement
    docs.sort((a, b) {
      final aDate = a['createdAt'] as String? ?? '';
      final bDate = b['createdAt'] as String? ?? '';
      return bDate.compareTo(aDate); // newest first
    });

    return docs;
  }

  /// Toggle saved state of an outfit.
  static Future<void> toggleOutfitSaved(
    String userId,
    String outfitId,
    bool isSaved,
  ) async {
    await _outfits(userId).doc(outfitId).update({'isSaved': isSaved});
  }

  /// Delete an outfit.
  static Future<void> deleteOutfit(String userId, String outfitId) async {
    await _outfits(userId).doc(outfitId).delete();
  }

  // ─────────────────────────────────────────────
  // EVENTS
  // ─────────────────────────────────────────────

  /// Save a calendar event.
  static Future<void> saveEvent(
    String userId,
    String eventId,
    Map<String, dynamic> data,
  ) async {
    await _events(userId).doc(eventId).set(data, SetOptions(merge: true));
  }

  /// Get all events for a user.
  static Future<List<Map<String, dynamic>>> getEvents(String userId) async {
    final snapshot = await _events(userId)
        .orderBy('date', descending: false)
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data() as Map<String, dynamic>;
      data['id'] = doc.id;
      return data;
    }).toList();
  }

  /// Delete a calendar event.
  static Future<void> deleteEvent(String userId, String eventId) async {
    await _events(userId).doc(eventId).delete();
  }

  // ─────────────────────────────────────────────
  // DISLIKED OUTFITS
  // ─────────────────────────────────────────────

  /// Persist a disliked outfit ID so it's never shown again.
  static Future<void> addDislikedOutfit(String userId, String outfitId) async {
    await _dislikedOutfits(userId)
        .doc(outfitId)
        .set({'disliked_at': FieldValue.serverTimestamp()});
  }

  /// Load all persisted disliked outfit IDs for a user.
  static Future<Set<String>> getDislikedOutfitIds(String userId) async {
    final snapshot = await _dislikedOutfits(userId).get();
    return snapshot.docs.map((doc) => doc.id).toSet();
  }
}
