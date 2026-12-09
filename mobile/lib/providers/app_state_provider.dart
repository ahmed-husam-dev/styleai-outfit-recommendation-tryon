import 'dart:async' show unawaited;
import 'dart:math' show Random;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:styleai/models/user_model.dart';
import 'package:styleai/models/wardrobe_item_model.dart';
import 'package:styleai/models/event_model.dart';
import 'package:styleai/models/outfit_model.dart';
import 'package:styleai/services/api_service.dart';
import 'package:styleai/services/firestore_service.dart';
import 'package:styleai/services/notification_service.dart';

/// StyleAI — App State Provider
/// Single source of truth for all real app data.
/// Manages: user profile, wardrobe, events, outfits.
///
/// Usage:
///   // Read data
///   final appState = context.watch<AppStateProvider>();
///
///   // Call methods
///   context.read<AppStateProvider>().addWardrobeItem(item);

class AppStateProvider extends ChangeNotifier {

  // ─────────────────────────────────────────────
  // 👤 USER
  // ─────────────────────────────────────────────
  UserModel? _user;

  UserModel? get user => _user;

  bool get isLoggedIn  => _user != null;
  bool get isGuest     => _user?.isGuest ?? false;
  bool get hasProfile  => _user?.isProfileComplete ?? false;

  /// Called after login / register
  void setUser(UserModel user) {
    _user = user;
    notifyListeners();
  }

  /// Called after Complete Profile screen
  void updateProfile({
    required String       name,
    required String       gender,
    required double       height,
    required double       weight,
    required String       bodyShape,
    required List<String> stylePreferences,
    bool                  hasPhoto     = false,
    String                faceImageUrl = '',
    String                skinColor    = '',
    String                bodyImageUrl = '',
  }) {
    if (_user == null) return;
    _user = _user!.copyWith(
      name:             name,
      gender:           gender,
      height:           height,
      weight:           weight,
      bodyShape:        bodyShape,
      stylePreferences: stylePreferences,
      hasPhoto:         hasPhoto,
      faceImageUrl:     faceImageUrl,
      skinColor:        skinColor,
      bodyImageUrl:     bodyImageUrl,
    );
    notifyListeners();
  }

  /// Called on logout
  void logout() {
    _user                    = null;
    _wardrobe                = [];
    _events                  = [];
    _outfits                 = [];
    _eventOutfitCandidates   = {};
    _eventOutfitIndices      = {};
    _confirmedEvents.clear();
    _confirmedEventIndices.clear();
    _confirmedBasePerEvent.clear();
    _eventOutfitOriginals.clear();
    _eventOutfitDisplayPool.clear();
    _eventPoolCounts.clear();
    _reloadingEventOutfits.clear();
    notifyListeners();
  }

  // ─────────────────────────────────────────────
  // 👗 WARDROBE
  // ─────────────────────────────────────────────
  List<WardrobeItemModel> _wardrobe = [];

  List<WardrobeItemModel> get wardrobe => List.unmodifiable(_wardrobe);

  int get wardrobeCount => _wardrobe.length;

  /// Items filtered by category
  List<WardrobeItemModel> itemsByCategory(String category) {
    if (category == 'All') return wardrobe;
    return _wardrobe.where((i) => i.category == category).toList();
  }

  /// Add a new clothing item
  void addWardrobeItem(WardrobeItemModel item) {
    _wardrobe.add(item);
    notifyListeners();
  }

  /// Remove a clothing item
  void removeWardrobeItem(String id) {
    _wardrobe.removeWhere((i) => i.id == id);
    notifyListeners();
  }

  /// Update an existing item
  void updateWardrobeItem(WardrobeItemModel updated) {
    final index = _wardrobe.indexWhere((i) => i.id == updated.id);
    if (index != -1) {
      _wardrobe[index] = updated;
      notifyListeners();
    }
  }

  /// Get item by id
  WardrobeItemModel? getItemById(String id) {
    try {
      return _wardrobe.firstWhere((i) => i.id == id);
    } catch (_) {
      return null;
    }
  }

  /// Get multiple items by ids
  List<WardrobeItemModel> getItemsByIds(List<String> ids) {
    return ids
        .map((id) => getItemById(id))
        .where((item) => item != null)
        .cast<WardrobeItemModel>()
        .toList();
  }

  // ─────────────────────────────────────────────
  // 📅 EVENTS
  // ─────────────────────────────────────────────
  List<EventModel> _events = [];

  List<EventModel> get events => List.unmodifiable(_events);

  /// Today's events sorted by start time
  List<EventModel> get todayEvents {
    final today = DateTime.now();
    return _events
        .where((e) =>
            e.date.year  == today.year &&
            e.date.month == today.month &&
            e.date.day   == today.day)
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
  }

  /// Upcoming events within the next 7 days (today included), sorted by date+time
  List<EventModel> get upcomingEvents {
    final now   = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final limit = today.add(const Duration(days: 7));
    return _events
        .where((e) {
          final d = DateTime(e.date.year, e.date.month, e.date.day);
          return !d.isBefore(today) && d.isBefore(limit);
        })
        .toList()
      ..sort((a, b) {
        final dateCmp = a.date.compareTo(b.date);
        return dateCmp != 0 ? dateCmp : a.startTime.compareTo(b.startTime);
      });
  }

  /// Events for a specific date
  List<EventModel> eventsForDate(DateTime date) {
    return _events
        .where((e) =>
            e.date.year  == date.year &&
            e.date.month == date.month &&
            e.date.day   == date.day)
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
  }

  /// Dates that have events (for calendar dots)
  Set<String> get datesWithEvents {
    return _events.map((e) {
      return '${e.date.year}-'
          '${e.date.month.toString().padLeft(2, '0')}-'
          '${e.date.day.toString().padLeft(2, '0')}';
    }).toSet();
  }

  /// Add a new event — updates local state immediately, then persists to backend.
  /// The backend-assigned ID replaces the local temp ID once the call returns.
  Future<void> addEvent(EventModel event) async {
    _events.add(event);
    notifyListeners();

    // Schedule outfit-reminder notification 1 hour before the event.
    // (Cancelled automatically when the user confirms an outfit.)
    if (_notificationsEnabled) {
      unawaited(NotificationService.scheduleEventReminder(event));
    }

    final uid = _user?.uid;
    if (uid == null) return;
    try {
      final result = await ApiService.createEvent(
        userId: uid,
        eventData: event.toApiMap(),
      );
      final backendId = (result['event'] as Map?)?['id'] as String?;
      if (backendId != null && backendId.isNotEmpty && backendId != event.id) {
        final idx = _events.indexWhere((e) => e.id == event.id);
        if (idx != -1) {
          // Re-schedule with the permanent backend ID
          unawaited(NotificationService.cancelEventReminder(event.id));
          _events[idx] = _events[idx].copyWith(id: backendId);
          if (_notificationsEnabled) {
            unawaited(NotificationService.scheduleEventReminder(_events[idx]));
          }
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('[AppState] addEvent backend error: $e');
    }
  }

  /// Remove an event — removes locally, cleans up outfit state, then deletes
  /// from backend.
  ///
  /// Deleting an event also:
  ///   • removes its worn-outfit record from Firestore so the outfit is
  ///     no longer excluded from other events' candidate lists
  ///   • clears its confirmed base from _confirmedBasePerEvent so
  ///     _rebuildFilteredCandidates stops hiding that outfit for others
  ///   • purges all per-event outfit state (originals, candidates, indices)
  Future<void> removeEvent(String id) async {
    _events.removeWhere((e) => e.id == id);

    // ── Clean up all in-memory outfit state for this event ──────────────────
    _confirmedBasePerEvent.remove(id);
    _confirmedEvents.remove(id);
    _confirmedEventIndices.remove(id);
    _eventOutfitOriginals.remove(id);
    _eventOutfitDisplayPool.remove(id);
    _eventOutfitCandidates.remove(id);
    _eventPoolCounts.remove(id);
    _eventOutfitIndices.remove(id);

    // Rebuild so the deleted event's outfit is no longer hidden from others
    _rebuildFilteredCandidates(notify: false);
    notifyListeners();

    final uid = _user?.uid;
    if (uid == null) return;
    // Cancel the notification — event no longer exists
    unawaited(NotificationService.cancelEventReminder(id));
    try {
      // Delete the worn record first so the outfit is available immediately
      await ApiService.deleteWornOutfits(uid, eventId: id);
      await ApiService.deleteEvent(uid, id);
    } catch (e) {
      debugPrint('[AppState] removeEvent backend error: $e');
    }
  }

  /// Update an event — updates locally, then syncs to backend.
  Future<void> updateEvent(EventModel updated) async {
    final index = _events.indexWhere((e) => e.id == updated.id);
    if (index != -1) {
      _events[index] = updated;
      notifyListeners();
    }

    // Re-schedule notification in case date/time changed.
    // Only re-schedule if the event has no confirmed outfit yet.
    if (updated.confirmedOutfitIds.isEmpty) {
      unawaited(NotificationService.cancelEventReminder(updated.id));
      if (_notificationsEnabled) {
        unawaited(NotificationService.scheduleEventReminder(updated));
      }
    }

    final uid = _user?.uid;
    if (uid == null) return;
    try {
      await ApiService.updateEvent(
        userId: uid,
        eventId: updated.id,
        data: updated.toApiMap(),
      );
    } catch (e) {
      debugPrint('[AppState] updateEvent backend error: $e');
    }
  }

  // ─────────────────────────────────────────────
  // 🎯 EVENT OUTFIT ASSIGNMENTS
  // ─────────────────────────────────────────────
  // _eventOutfitOriginals:   full quality pool as returned by the backend —
  //   never mutated after loading.  May be 50–100+ outfits.
  // _eventOutfitDisplayPool: 10 randomly-sampled outfits from originals shown
  //   in the carousel.  Re-sampled daily (date seed) or on re-recommend tap
  //   (timestamp seed) so the app feels dynamic.
  // _eventOutfitCandidates:  cross-event-filtered view of _eventOutfitDisplayPool.
  //   Used only to determine the default starting index for unconfirmed events
  //   so a fresh, non-conflicting outfit is shown first.  Navigation always
  //   works on the full display pool so the user can browse all options.
  // _eventPoolCounts:        total originals count per event (for "10 of N" label).
  Map<String, List<Map<String, dynamic>>> _eventOutfitOriginals    = {};
  final Map<String, List<Map<String, dynamic>>> _eventOutfitDisplayPool  = {};
  Map<String, List<Map<String, dynamic>>> _eventOutfitCandidates   = {};
  final Map<String, int>                        _eventPoolCounts         = {};

  // Current selection index per event (0 = first shown / primary).
  // Indices refer to _eventOutfitDisplayPool (the full browsable pool).
  Map<String, int> _eventOutfitIndices = {};

  // ── Number of items in the total quality pool (before random sampling) ──
  /// Total number of valid outfit candidates the AI found for this event.
  /// Used in the UI for the "showing 10 of N matches" label.
  int eventPoolCount(String eventId) => _eventPoolCounts[eventId] ?? 0;

  // ── Constants ──
  static const int _displayPoolSize = 10;

  /// Get the currently selected outfit for a given event (by event ID).
  Map<String, dynamic>? getEventOutfit(String eventId) {
    final pool = _eventOutfitDisplayPool[eventId];
    if (pool == null || pool.isEmpty) return null;
    final idx = (_eventOutfitIndices[eventId] ?? 0).clamp(0, pool.length - 1);
    return pool[idx];
  }

  /// Returns the confirmed outfit map (including AI score) for an event.
  /// Returns null if candidates are not yet loaded (e.g. past event) or
  /// the event has no confirmed outfit.
  Map<String, dynamic>? getConfirmedOutfit(String eventId) {
    final idx = _confirmedEventIndices[eventId];
    if (idx == null) return null;
    final pool = _eventOutfitDisplayPool[eventId];
    if (pool == null || idx >= pool.length) return null;
    return pool[idx];
  }

  /// How many outfit candidates exist for an event (for UI hints like "2 / 5").
  /// Uses the display pool so all sampled outfits are navigable.
  int eventOutfitCount(String eventId) =>
      _eventOutfitDisplayPool[eventId]?.length ?? 0;

  /// Current outfit index for an event (1-based for display).
  int eventOutfitIndex(String eventId) =>
      (_eventOutfitIndices[eventId] ?? 0) + 1;

  /// Rotate to the next outfit candidate for this event (wraps around).
  void nextEventOutfit(String eventId) {
    final pool = _eventOutfitDisplayPool[eventId];
    if (pool == null || pool.length <= 1) return;
    final current = _eventOutfitIndices[eventId] ?? 0;
    _eventOutfitIndices[eventId] = (current + 1) % pool.length;
    notifyListeners();
  }

  /// Rotate to the previous outfit candidate for this event (wraps around).
  void previousEventOutfit(String eventId) {
    final pool = _eventOutfitDisplayPool[eventId];
    if (pool == null || pool.length <= 1) return;
    final current = _eventOutfitIndices[eventId] ?? 0;
    _eventOutfitIndices[eventId] =
        (current - 1 + pool.length) % pool.length;
    notifyListeners();
  }

  // ── Confirmed-outfit index restoration ───────────────────────────────────

  /// After re-sampling the display pool, the carousel index may point to the
  /// wrong outfit because `_restoreConfirmedOutfits` skips events already
  /// marked confirmed (to avoid overwriting session state on initial load).
  ///
  /// This targeted helper scans the NEW candidates for the event's confirmed
  /// clothing-base fingerprint and updates both index maps so the carousel
  /// always lands on the outfit the user actually chose.
  void _repositionConfirmedOutfit(String eventId) {
    if (!(_confirmedEvents[eventId] ?? false)) return;

    final confFp = _confirmedBasePerEvent[eventId];
    if (confFp == null || confFp.isEmpty) return;

    final pool = _eventOutfitDisplayPool[eventId];
    if (pool == null || pool.isEmpty) return;

    // _sampleDisplayPool guarantees the confirmed outfit is at index 0,
    // so we set both indices to 0 directly.  We still verify the fingerprint
    // matches as a safety check — fall back to a linear scan if not.
    if (pool.isNotEmpty && _clothingBaseFp(pool[0]) == confFp) {
      _confirmedEventIndices[eventId] = 0;
      _eventOutfitIndices[eventId]    = 0;
      return;
    }

    // Fallback: scan for the confirmed outfit.
    for (int i = 0; i < pool.length; i++) {
      if (_clothingBaseFp(pool[i]) == confFp) {
        _confirmedEventIndices[eventId] = i;
        _eventOutfitIndices[eventId]    = i;
        return;
      }
    }
    debugPrint('[AppState] _repositionConfirmedOutfit: '
        'confirmed outfit not found in new pool for $eventId');
  }

  // ── Sampling helpers ──────────────────────────────────────────────────────

  /// Integer seed that is stable within a calendar day for a given event.
  /// Changes automatically the next day so daily rotation is free.
  int _dateSeed(String eventId) {
    final now = DateTime.now();
    return '${eventId}_${now.year}_${now.month}_${now.day}'.hashCode.abs();
  }

  /// Randomly sample up to [_displayPoolSize] outfits from
  /// `_eventOutfitOriginals[eventId]`.
  ///
  /// Rules:
  ///  • If the pool has ≤ [_displayPoolSize] items, return all of them shuffled.
  ///  • If the event has a confirmed outfit (stored in _events), it is always
  ///    included in the sample so `_restoreConfirmedOutfits` can find it.
  ///  • Remaining slots are filled randomly.
  ///  • When [useDateSeed] is true (daily rotation / initial load) the same
  ///    10 are shown all day; when false (re-recommend tap) a timestamp seed
  ///    gives a fresh draw every time.
  List<Map<String, dynamic>> _sampleDisplayPool(
    String eventId, {
    bool useDateSeed = true,
  }) {
    final originals = _eventOutfitOriginals[eventId];
    if (originals == null || originals.isEmpty) return [];

    final seed = useDateSeed
        ? _dateSeed(eventId)
        : DateTime.now().microsecondsSinceEpoch;
    final rng = Random(seed);

    // Small pool — show everything, just shuffle the order.
    if (originals.length <= _displayPoolSize) {
      return List<Map<String, dynamic>>.from(originals)..shuffle(rng);
    }

    // Find the confirmed outfit (if any) so it is always included.
    Map<String, dynamic>? confirmedOutfit;
    final eventIdx = _events.indexWhere((e) => e.id == eventId);
    if (eventIdx != -1) {
      final ids = _events[eventIdx].confirmedOutfitIds;
      if (ids.isNotEmpty) {
        final confNonShoe = ids.where((id) {
          final item = getItemById(id);
          return item != null && item.category != 'Shoes';
        }).toList()
          ..sort();
        final confFp = confNonShoe.join(',');
        if (confFp.isNotEmpty) {
          for (final o in originals) {
            if (_clothingBaseFp(o) == confFp) {
              confirmedOutfit = o;
              break;
            }
          }
        }
      }
    }

    // Shuffle the non-confirmed outfits and pick enough to fill 10 slots.
    final others = originals
        .where((o) => o != confirmedOutfit)
        .toList()
      ..shuffle(rng);

    final sampled = <Map<String, dynamic>>[];
    if (confirmedOutfit != null) sampled.add(confirmedOutfit);
    sampled.addAll(others.take(_displayPoolSize - sampled.length));

    // Confirmed outfit stays at index 0 (first in carousel) so the user
    // always sees their chosen outfit first after re-recommend.
    // The remaining 9 are already shuffled randomly.
    return sampled;
  }

  /// Store incoming candidates into the originals map, then rebuild the
  /// filtered view.  Confirmed events keep their index and state.
  /// Keys in [incoming] must be event IDs (not titles).
  void _setEventOutfitCandidates(
      Map<String, List<Map<String, dynamic>>> incoming) {
    // Merge into the immutable originals store (full quality pool).
    _eventOutfitOriginals = {..._eventOutfitOriginals, ...incoming};

    // Record total pool size per event for the "10 of N matches" label.
    for (final key in incoming.keys) {
      _eventPoolCounts[key] = incoming[key]!.length;
    }

    // Build the random-10 display pool for each incoming event.
    for (final key in incoming.keys) {
      _eventOutfitDisplayPool[key] =
          _sampleDisplayPool(key, useDateSeed: true);
    }

    // Reset index only for events the user hasn't confirmed yet.
    for (final key in incoming.keys) {
      if (!(_confirmedEvents[key] ?? false)) {
        _eventOutfitIndices.remove(key);
      }
    }

    // Rebuild the cross-event-filtered view from the display pool.
    _rebuildFilteredCandidates(notify: false);
    notifyListeners();
  }

  // ─────────────────────────────────────────────
  // 👕 WORN OUTFIT CONFIRMATION
  // ─────────────────────────────────────────────
  /// Tracks which event the user has confirmed their outfit for this session.
  final Map<String, bool> _confirmedEvents = {};

  /// The candidate index (in the filtered view) that was confirmed per event.
  /// "Outfit Confirmed ✓" only shows when the currently displayed outfit
  /// matches this index — navigating elsewhere shows "I'm wearing this".
  final Map<String, int> _confirmedEventIndices = {};

  /// The SINGLE currently confirmed clothing-base fingerprint per event.
  /// Maps event ID → fingerprint of non-shoe item IDs (sorted, comma-joined).
  /// Only the CURRENT confirmation is stored — changing your mind replaces it,
  /// so old outfits are restored to other events automatically.
  final Map<String, String> _confirmedBasePerEvent = {};

  /// True only when the outfit currently on screen is the one the user confirmed.
  bool isEventConfirmed(String eventId) {
    if (!(_confirmedEvents[eventId] ?? false)) return false;
    final confirmedIdx = _confirmedEventIndices[eventId];
    if (confirmedIdx == null) return false;
    return (_eventOutfitIndices[eventId] ?? 0) == confirmedIdx;
  }

  /// Build a clothing-base fingerprint from a candidate outfit dict.
  /// Includes all items EXCEPT Shoes so every shoe variant of the same
  /// base shares one fingerprint.
  String _clothingBaseFp(Map<String, dynamic> candidate) {
    final items = (candidate['items'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    final ids = items
        .where((i) => (i['category'] as String?) != 'Shoes')
        .map((i) => (i['id'] as String?) ?? '')
        .where((id) => id.isNotEmpty)
        .toList()
      ..sort();
    return ids.join(',');
  }

  /// Rebuild _eventOutfitCandidates from _eventOutfitOriginals by filtering
  /// out the clothing base currently confirmed for EACH OTHER event.
  ///
  /// Example: Gym confirmed base X, Football confirmed base Y.
  ///   • Gym's list  = originals minus Y  (X stays — user can still see it)
  ///   • Football's list = originals minus X
  ///   • Unconfirmed events = originals minus (X ∪ Y)
  ///
  /// Because _confirmedBasePerEvent holds exactly ONE base per event,
  /// changing the Gym confirmation from X→Z automatically un-hides X in
  /// Football's list and hides Z instead.
  void _rebuildFilteredCandidates({bool notify = true}) {
    // Operate on the DISPLAY POOL (random 10), not the full originals.
    // Cross-event deduplication: exclude the clothing base confirmed for
    // every OTHER event so two "Meeting" events stay fully independent.
    for (final eventId in _eventOutfitDisplayPool.keys) {
      final displayPool = _eventOutfitDisplayPool[eventId]!;

      // Bases confirmed for all events OTHER than this one.
      final otherBases = _confirmedBasePerEvent.entries
          .where((e) => e.key != eventId)
          .map((e) => e.value)
          .toSet();

      final filtered = otherBases.isEmpty
          ? List<Map<String, dynamic>>.from(displayPool)
          : displayPool
              .where((c) => !otherBases.contains(_clothingBaseFp(c)))
              .toList();

      _eventOutfitCandidates[eventId] = filtered;

      // For unconfirmed events with conflicting bases, auto-select the first
      // non-conflicting outfit as the default so the user starts on a fresh
      // option.  Navigation still allows browsing the full display pool.
      if (!(_confirmedEvents[eventId] ?? false) &&
          otherBases.isNotEmpty &&
          filtered.isNotEmpty) {
        final preferred = filtered[0];
        final newIdx = displayPool.indexOf(preferred);
        if (newIdx != -1) _eventOutfitIndices[eventId] = newIdx;
      }
    }
    if (notify) notifyListeners();
  }

  /// Confirm the currently shown outfit for an event, log it to the backend
  /// so the engine won't suggest the same combination for 7 days, and
  /// immediately removes that clothing base from every other event's options.
  /// Confirm the currently shown outfit for an event.
  /// [eventId] is the unique event document ID — used as the key for all
  /// state maps so two events with the same title are fully independent.
  Future<void> logWornOutfit(
      String uid, String eventId, List<String> itemIds) async {
    if (itemIds.isEmpty) return;

    // Look up the event title for the worn-outfit API record (human-readable
    // label stored in Firestore; the engine reads it for contextual logging).
    final eventIdx    = _events.indexWhere((e) => e.id == eventId);
    final eventTitle  = eventIdx != -1 ? _events[eventIdx].title : eventId;

    // Record exactly which index was confirmed so the green button only
    // shows for that specific outfit when the user navigates with ←/→.
    _confirmedEvents[eventId]       = true;
    _confirmedEventIndices[eventId] = _eventOutfitIndices[eventId] ?? 0;

    // Update the single confirmed base for this event (replaces any old one).
    // This triggers a full rebuild so changing your mind on outfit A→B
    // restores A to other events and only hides B.
    final currentOutfit = getEventOutfit(eventId);
    if (currentOutfit != null) {
      final fp = _clothingBaseFp(currentOutfit);
      if (fp.isNotEmpty) {
        _confirmedBasePerEvent[eventId] = fp;
      }
    }
    // Rebuild filtered view — only the current confirmed base is excluded
    // from other events (not a growing accumulation of old choices).
    _rebuildFilteredCandidates();   // notifies listeners

    // Outfit is confirmed — cancel the "choose your outfit" reminder
    unawaited(NotificationService.cancelEventReminder(eventId));

    // Capture score and update local event model in one shot
    final score = (currentOutfit?['score'] as num?)?.toDouble();
    if (eventIdx != -1) {
      _events[eventIdx] = _events[eventIdx].copyWith(
        confirmedOutfitIds:   itemIds,
        confirmedOutfitScore: score,
      );
    }

    try {
      // Delete any previously logged worn record for this event BEFORE adding
      // the new one.  Without this, every outfit-change adds another record
      // whose fingerprint is then excluded from future candidates — over time
      // the pool shrinks even though the user only confirmed ONE outfit per event.
      if (eventId.isNotEmpty) {
        await ApiService.deleteWornOutfits(uid, eventId: eventId);
      }

      // Save confirmed outfit IDs + score on the event document (survives restarts)
      if (eventId.isNotEmpty) {
        await ApiService.confirmEventOutfit(
          userId:  uid,
          eventId: eventId,
          itemIds: itemIds,
          score:   score,
        );
      }
      // Log to worn-outfits subcollection for the 7-day engine exclusion.
      // Exactly ONE record per event is guaranteed by the delete above.
      await ApiService.logWornOutfit(
        userId:     uid,
        eventTitle: eventTitle,
        itemIds:    itemIds,
        eventId:    eventId,
      );
    } catch (e) {
      debugPrint('[AppState] logWornOutfit error: $e');
      // Keep confirmed=true locally — the user made their choice;
      // a backend failure doesn't change that.
    }
  }

  /// Un-confirm the outfit for an event — clears the confirmed state, deletes
  /// the worn record, and re-schedules the outfit-reminder notification.
  /// The freed outfit reappears immediately in other events' candidate lists.
  Future<void> clearEventOutfit(String uid, String eventId) async {
    // ── Clear in-memory state ──────────────────────────────────────────────
    _confirmedEvents.remove(eventId);
    _confirmedEventIndices.remove(eventId);
    _confirmedBasePerEvent.remove(eventId);
    // Reset to best candidate (index 0) so home screen shows the top pick
    _eventOutfitIndices[eventId] = 0;

    // Update local event model — clear confirmed IDs + score
    final idx = _events.indexWhere((e) => e.id == eventId);
    if (idx != -1) {
      _events[idx] = _events[idx].copyWith(
        confirmedOutfitIds:   [],
        confirmedOutfitScore: null,
      );
      // Re-schedule reminder since outfit is no longer confirmed
      if (_notificationsEnabled) {
        unawaited(NotificationService.scheduleEventReminder(_events[idx]));
      }
    }

    // Freed outfit reappears in other events' candidate lists immediately
    _rebuildFilteredCandidates();   // notifies

    try {
      await ApiService.deleteWornOutfits(uid, eventId: eventId);
      // Clear confirmed outfit IDs + score on the event document
      await ApiService.confirmEventOutfit(
        userId:  uid,
        eventId: eventId,
        itemIds: [],
      );
    } catch (e) {
      debugPrint('[AppState] clearEventOutfit error: $e');
    }
  }

  // ─────────────────────────────────────────────
  // 🔄 PER-EVENT RE-RECOMMEND
  // ─────────────────────────────────────────────

  /// Tracks which events are currently being individually reloaded.
  final Map<String, bool> _reloadingEventOutfits = {};

  /// True while a fresh recommendation is being fetched for [eventId].
  bool isReloadingEventOutfit(String eventId) =>
      _reloadingEventOutfits[eventId] ?? false;

  /// Re-sample a fresh random 10 outfits for a single event from the cached
  /// quality pool.  No network call — instant result.
  ///
  /// Uses a timestamp seed so each tap draws a genuinely different set of 10
  /// from the full pool (vs the date-seeded daily rotation on initial load).
  /// Preserves confirmed state — the confirmed outfit is always included in
  /// the new sample so the "Outfit Confirmed ✓" badge stays visible.
  ///
  /// Falls back to a full backend reload if the quality pool has not been
  /// loaded yet for this event (e.g. event was just created).
  Future<void> reloadEventOutfit(String userId, String eventId) async {
    if (_reloadingEventOutfits[eventId] == true) return;

    final eventIdx = _events.indexWhere((e) => e.id == eventId);
    if (eventIdx == -1) return;

    _reloadingEventOutfits[eventId] = true;
    notifyListeners();

    // ── Fast path: re-sample from cached quality pool ─────────────────────
    final originals = _eventOutfitOriginals[eventId];
    if (originals != null && originals.isNotEmpty) {
      // Brief pause so the spinner is visible (feels responsive, not instant).
      await Future.delayed(const Duration(milliseconds: 350));

      // Draw a fresh 10 using a timestamp seed — different every tap.
      _eventOutfitDisplayPool[eventId] =
          _sampleDisplayPool(eventId, useDateSeed: false);

      // Reset carousel to index 0 (unless already confirmed).
      if (!(_confirmedEvents[eventId] ?? false)) {
        _eventOutfitIndices.remove(eventId);
      }

      _rebuildFilteredCandidates(notify: false);
      // Reposition carousel to the confirmed outfit in the new pool.
      // _restoreConfirmedOutfits() skips already-confirmed events, so we use
      // the targeted helper that always finds and restores the correct index.
      _repositionConfirmedOutfit(eventId);

      _reloadingEventOutfits[eventId] = false;
      notifyListeners();
      return;
    }

    // ── Slow path: quality pool not cached yet — call backend ─────────────
    try {
      final wardrobeMaps = _wardrobe.map((item) => {
        'id':          item.id,
        'name':        item.name,
        'category':    item.category,
        'subcategory': item.subcategory,
        'color':       item.color,
        'color_rgb':   item.colorRgb,
        'style':       item.style,
        'description': item.description,
        'image_url':   item.imageUrl,
      }).toList();

      final result = await ApiService.getEventOutfits(
        userId:        userId,
        events:        [_events[eventIdx].toRecommendMap()],
        wardrobeItems: wardrobeMaps,
        weather:       _weather,
        gender:        _user?.gender ?? 'men',
      );

      final raw = result['event_outfits'] as Map<String, dynamic>? ?? {};
      if (raw.isNotEmpty) {
        final parsed = <String, List<Map<String, dynamic>>>{};
        raw.forEach((key, data) {
          try {
            final candidates = <Map<String, dynamic>>[];
            if (data is List) {
              for (final item in data) {
                final outfit = Map<String, dynamic>.from(item as Map);
                if ((outfit['items'] as List? ?? []).isNotEmpty) {
                  candidates.add(outfit);
                }
              }
            } else if (data is Map) {
              final outfit = Map<String, dynamic>.from(data);
              if ((outfit['items'] as List? ?? []).isNotEmpty) {
                candidates.add(outfit);
              }
            }
            if (candidates.isNotEmpty) parsed[key] = candidates;
          } catch (_) {}
        });

        if (parsed.isNotEmpty) {
          // Store new originals (full quality pool from backend).
          _eventOutfitOriginals = {..._eventOutfitOriginals, ...parsed};
          for (final k in parsed.keys) {
            _eventPoolCounts[k] = parsed[k]!.length;
            // Build fresh display pool with timestamp seed.
            _eventOutfitDisplayPool[k] =
                _sampleDisplayPool(k, useDateSeed: false);
          }
          // Reset index unless already confirmed.
          if (!(_confirmedEvents[eventId] ?? false)) {
            _eventOutfitIndices.remove(eventId);
          }
          _rebuildFilteredCandidates(notify: false);
          _repositionConfirmedOutfit(eventId);
        }
      }
    } catch (e) {
      debugPrint('[AppState] reloadEventOutfit error: $e');
    } finally {
      _reloadingEventOutfits[eventId] = false;
      notifyListeners();
    }
  }

  /// Compatibility shim: Discover screen sends a single outfit per event.
  /// Wrap it in a list so the same candidate infrastructure is used.
  void setEventOutfitItems(Map<String, Map<String, dynamic>> outfits) {
    final wrapped = outfits.map(
      (k, v) => MapEntry(k, [v]),
    );
    _setEventOutfitCandidates(wrapped);
  }

  /// Convenience: just the items list for the currently selected outfit.
  List<Map<String, dynamic>>? getEventOutfitItems(String eventId) {
    final outfit = getEventOutfit(eventId);
    if (outfit == null) return null;
    final items = outfit['items'] as List?;
    return items?.cast<Map<String, dynamic>>();
  }

  // ─────────────────────────────────────────────
  // 👔 OUTFITS
  // ─────────────────────────────────────────────
  List<OutfitModel> _outfits = [];

  List<OutfitModel> get outfits => List.unmodifiable(_outfits);

  /// Only saved outfits
  List<OutfitModel> get savedOutfits =>
      _outfits.where((o) => o.isSaved).toList();

  /// Favorite outfits
  List<OutfitModel> get favoriteOutfits =>
      _outfits.where((o) => o.isFavorite).toList();

  int get savedOutfitsCount => savedOutfits.length;

  /// Add / save an outfit — persists to Firestore
  void addOutfit(OutfitModel outfit) {
    final exists = _outfits.any((o) => o.id == outfit.id);
    if (!exists) {
      _outfits.add(outfit);
    } else {
      final index = _outfits.indexWhere((o) => o.id == outfit.id);
      _outfits[index] = outfit;
    }
    notifyListeners();

    final uid = _user?.uid;
    if (uid != null) {
      FirestoreService.saveOutfit(uid, outfit.id, outfit.toMap());
    }
  }

  /// Remove an outfit — deletes from Firestore
  void removeOutfit(String id) {
    _outfits.removeWhere((o) => o.id == id);
    notifyListeners();

    final uid = _user?.uid;
    if (uid != null) {
      FirestoreService.deleteOutfit(uid, id);
    }
  }

  /// Toggle saved status
  void toggleSaved(String id) {
    final index = _outfits.indexWhere((o) => o.id == id);
    if (index != -1) {
      _outfits[index] = _outfits[index].copyWith(
          isSaved: !_outfits[index].isSaved);
      notifyListeners();
    }
  }

  /// Toggle favorite status
  void toggleFavorite(String id) {
    final index = _outfits.indexWhere((o) => o.id == id);
    if (index != -1) {
      _outfits[index] = _outfits[index].copyWith(
          isFavorite: !_outfits[index].isFavorite);
      notifyListeners();
    }
  }

  /// Get outfit by id
  OutfitModel? getOutfitById(String id) {
    try {
      return _outfits.firstWhere((o) => o.id == id);
    } catch (_) {
      return null;
    }
  }

  // ─────────────────────────────────────────────
  // 📏 MEASUREMENT UNITS
  // ─────────────────────────────────────────────
  String _measurementUnit = 'Metric'; // 'Metric' or 'Imperial'

  String get measurementUnit => _measurementUnit;
  bool get isMetric => _measurementUnit == 'Metric';

  void setMeasurementUnit(String unit) {
    _measurementUnit = unit;
    notifyListeners();
  }

  /// Convert height for display (stored as cm)
  String displayHeight(double cm) {
    if (isMetric) return '${cm.toStringAsFixed(0)} cm';
    final totalInches = cm / 2.54;
    final feet = (totalInches / 12).floor();
    final inches = (totalInches % 12).round();
    return '$feet\'$inches"';
  }

  /// Convert weight for display (stored as kg)
  String displayWeight(double kg) {
    if (isMetric) return '${kg.toStringAsFixed(0)} kg';
    return '${(kg * 2.20462).toStringAsFixed(0)} lb';
  }

  // ─────────────────────────────────────────────
  // ☁️  FIRESTORE SYNC
  // ─────────────────────────────────────────────
  bool _isLoadingData = false;

  /// True while loading wardrobe/events/outfits from Firestore
  bool get isLoadingData => _isLoadingData;

  /// Load all user data from Firestore — call once after login.
  Future<void> loadFromFirestore(String userId) async {
    _isLoadingData = true;
    notifyListeners();

    // Load persisted permission preferences before any feature is used
    await loadPermissionPrefs();

    try {
      // Wardrobe items
      final wardrobeData = await FirestoreService.getWardrobeItems(userId);
      _wardrobe = wardrobeData
          .map((m) => WardrobeItemModel.fromMap(m))
          .toList();

      // Calendar events — load from backend (authoritative source)
      try {
        final eventsData = await ApiService.getEvents(userId);
        _events = eventsData.map((m) => EventModel.fromMap(m)).toList();
      } catch (_) {
        // Fall back to direct Firestore read if backend unreachable
        final eventsData = await FirestoreService.getEvents(userId);
        _events = eventsData.map((m) => EventModel.fromMap(m)).toList();
      }

      // Saved outfits
      final outfitsData = await FirestoreService.getSavedOutfits(userId);
      _outfits = outfitsData
          .map((m) => OutfitModel.fromMap(m))
          .toList();
    } catch (e) {
      debugPrint('[AppState] loadFromFirestore error: $e');
    } finally {
      _isLoadingData = false;
      notifyListeners();
    }

    // Fire event-outfit recommendations in the background so HomeScreen
    // shows outfit thumbnails without requiring the user to open Discover.
    unawaited(loadEventOutfits(userId));
  }

  bool _isLoadingEventOutfits = false;
  bool get isLoadingEventOutfits => _isLoadingEventOutfits;

  /// Match each event's `confirmedOutfitIds` against the loaded candidates
  /// and restore the confirmed state so it survives app restarts.
  ///
  /// Two-pass approach:
  ///   Pass 1 — populate _confirmedBasePerEvent for EVERY event that has
  ///             confirmedOutfitIds, even past events without loaded candidates.
  ///             This ensures cross-event filtering works across app restarts
  ///             (e.g. Football's confirmed base excludes it from Gym).
  ///   Pass 2 — restore _confirmedEvents / _confirmedEventIndices only for
  ///             events whose candidates are actually loaded (so the UI can
  ///             show the green "Outfit Confirmed ✓" button on the right card).
  void _restoreConfirmedOutfits() {
    bool changed = false;

    // ── Pass 1: register confirmed base for every event ──────────────────
    // Keyed by event ID so two events with the same title are independent.
    for (final event in _events) {
      final ids = event.confirmedOutfitIds;
      if (ids.isEmpty) continue;

      final eventId = event.id;
      // Don't overwrite a choice already made this session
      if (_confirmedBasePerEvent.containsKey(eventId)) continue;

      // Build clothing-base fingerprint: non-Shoe item IDs (sorted)
      final nonShoeIds = ids.where((id) {
        final item = getItemById(id);
        return item != null && item.category != 'Shoes';
      }).toList()..sort();
      final fp = nonShoeIds.join(',');
      if (fp.isEmpty) continue;

      _confirmedBasePerEvent[eventId] = fp;
      changed = true;
    }

    // ── Pass 2: restore index / confirmed-flag for events with candidates ─
    for (final event in _events) {
      final ids = event.confirmedOutfitIds;
      if (ids.isEmpty) continue;

      final eventId = event.id;
      if (_confirmedEvents[eventId] == true) continue;

      final pool = _eventOutfitDisplayPool[eventId];
      if (pool == null || pool.isEmpty) continue;

      final confirmedBaseFp = _confirmedBasePerEvent[eventId] ?? '';
      if (confirmedBaseFp.isEmpty) continue;

      for (int i = 0; i < pool.length; i++) {
        if (_clothingBaseFp(pool[i]) == confirmedBaseFp) {
          _confirmedEvents[eventId]       = true;
          _confirmedEventIndices[eventId] = i;
          // Also position the home-screen carousel at the confirmed outfit
          // so it's the first thing the user sees after an app restart,
          // not a random outfit at index 0.
          _eventOutfitIndices[eventId]    = i;
          changed = true;
          break;
        }
      }
    }

    // Rebuild filtered view — confirmed bases from ALL events are now
    // excluded from other events' candidate lists.
    if (changed) _rebuildFilteredCandidates();
  }

  /// Fetch AI outfit assignments for upcoming events and store in provider.
  /// Uses the /event-outfits endpoint which sends wardrobe items directly
  /// (no Firestore lookup on backend) and allows up to 2 minutes.
  /// Called automatically after login; also callable on demand (e.g. button tap).
  Future<void> loadEventOutfits(String userId) async {
    final events = upcomingEvents;
    if (events.isEmpty) return;
    if (_isLoadingEventOutfits) return;

    _isLoadingEventOutfits = true;
    notifyListeners();

    try {
      // Send wardrobe items directly — backend skips Firestore lookup
      final wardrobeMaps = _wardrobe.map((item) => {
        'id':          item.id,
        'name':        item.name,
        'category':    item.category,
        'subcategory': item.subcategory,
        'color':       item.color,
        'color_rgb':   item.colorRgb,
        'style':       item.style,
        'description': item.description,
        'image_url':   item.imageUrl,
      }).toList();

      final gender = _user?.gender ?? 'men';

      final result = await ApiService.getEventOutfits(
        userId:        userId,
        events:        events.map((e) => e.toRecommendMap()).toList(),
        wardrobeItems: wardrobeMaps,
        weather:       _weather,
        gender:        gender,
      );

      // event_outfits is now {event_name: [candidate1, candidate2, ...]}
      final raw = result['event_outfits'] as Map<String, dynamic>? ?? {};
      if (raw.isNotEmpty) {
        final parsed = <String, List<Map<String, dynamic>>>{};
        raw.forEach((name, data) {
          try {
            final candidates = <Map<String, dynamic>>[];
            if (data is List) {
              for (final item in data) {
                final outfit = Map<String, dynamic>.from(item as Map);
                if ((outfit['items'] as List? ?? []).isNotEmpty) {
                  candidates.add(outfit);
                }
              }
            } else if (data is Map) {
              // Fallback: single outfit (older backend response)
              final outfit = Map<String, dynamic>.from(data);
              if ((outfit['items'] as List? ?? []).isNotEmpty) {
                candidates.add(outfit);
              }
            }
            if (candidates.isNotEmpty) parsed[name] = candidates;
          } catch (_) {}
        });
        if (parsed.isNotEmpty) _setEventOutfitCandidates(parsed);
      }
      // Restore any previously confirmed outfits that are stored on the
      // event documents — runs after candidates are in place.
      _restoreConfirmedOutfits();
    } catch (e) {
      debugPrint('[AppState] loadEventOutfits error: $e');
    } finally {
      _isLoadingEventOutfits = false;
      notifyListeners();
    }
  }

  // ─────────────────────────────────────────────
  // 🌤️  WEATHER
  // ─────────────────────────────────────────────
  Map<String, dynamic>? _weather;
  bool _isFetchingWeather = false;

  Map<String, dynamic>? get weather => _weather;
  bool get isFetchingWeather => _isFetchingWeather;

  /// Request location permission, get coordinates, fetch weather from backend.
  /// Silently fails if permission denied, location disabled, or backend unreachable.
  Future<void> fetchWeather() async {
    if (_isFetchingWeather) return;
    // Respect the user's in-app location preference
    if (!_locationEnabled) {
      debugPrint('[AppState] fetchWeather: location disabled by user preference.');
      return;
    }
    _isFetchingWeather = true;
    notifyListeners();

    try {
      // Check / request location permission
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        debugPrint('[AppState] fetchWeather: location permission denied.');
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 15),
        ),
      );

      debugPrint('[AppState] fetchWeather: got location '
          '${pos.latitude}, ${pos.longitude} — calling backend...');

      final result = await ApiService.getWeather(
          lat: pos.latitude, lon: pos.longitude);
      _weather = result['weather'] as Map<String, dynamic>?;
      debugPrint('[AppState] fetchWeather: success — $_weather');
    } catch (e) {
      // Log the real error so it's visible in the Flutter console
      debugPrint('[AppState] fetchWeather failed: $e');
    } finally {
      _isFetchingWeather = false;
      notifyListeners();
    }
  }

  // ─────────────────────────────────────────────
  // 👁️  TRY-ON PREVIEW
  // ─────────────────────────────────────────────

  /// ID of the outfit to auto-select when entering the Try-On tab.
  /// Set when navigating from Saved Outfits; cleared after use.
  String? _tryOnOutfitId;
  String? get tryOnOutfitId => _tryOnOutfitId;

  void setTryOnOutfitId(String? id) {
    _tryOnOutfitId = id;
    notifyListeners();
  }

  OutfitModel? _previewOutfit;

  /// Temporary outfit to preview in Try-On — never persisted to Firestore.
  OutfitModel? get previewOutfit => _previewOutfit;

  void setPreviewOutfit(OutfitModel? outfit) {
    _previewOutfit = outfit;
    notifyListeners();
  }

  void clearPreviewOutfit() {
    _previewOutfit = null;
    notifyListeners();
  }

  // ─────────────────────────────────────────────
  // 🧭 NAVIGATION
  // ─────────────────────────────────────────────
  int _selectedTabIndex = 0;

  int get selectedTabIndex => _selectedTabIndex;

  /// Switch the main bottom-nav tab programmatically.
  /// Use the index constants in MainLayout (0=Home, 1=Calendar,
  /// 2=Wardrobe, 3=TryOn, 4=Discover, 5=Profile).
  void switchToTab(int index) {
    if (_selectedTabIndex == index) return;
    _selectedTabIndex = index;
    notifyListeners();
  }

  // ─────────────────────────────────────────────
  // 🔔 PERMISSION PREFERENCES
  // ─────────────────────────────────────────────
  static const _kNotifKey  = 'perm_notifications';
  static const _kLocationKey = 'perm_location';
  static const _kCameraKey  = 'perm_camera';

  bool _notificationsEnabled = true;
  bool _locationEnabled      = true;
  bool _cameraEnabled        = true;

  bool get notificationsEnabled => _notificationsEnabled;
  bool get locationEnabled      => _locationEnabled;
  bool get cameraEnabled        => _cameraEnabled;

  /// Load saved permission preferences from SharedPreferences.
  /// Call once after user logs in.
  Future<void> loadPermissionPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    _notificationsEnabled = prefs.getBool(_kNotifKey)    ?? true;
    _locationEnabled      = prefs.getBool(_kLocationKey) ?? true;
    _cameraEnabled        = prefs.getBool(_kCameraKey)   ?? true;
    notifyListeners();
  }

  Future<void> setNotificationsEnabled(bool value) async {
    _notificationsEnabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kNotifKey, value);
  }

  Future<void> setLocationEnabled(bool value) async {
    _locationEnabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kLocationKey, value);
    // Clear cached weather immediately when location is disabled
    if (!value) {
      _weather = null;
      notifyListeners();
    }
  }

  Future<void> setCameraEnabled(bool value) async {
    _cameraEnabled = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kCameraKey, value);
  }

  // ─────────────────────────────────────────────
  // 🔧 UTILITIES
  // ─────────────────────────────────────────────

  /// Generate a unique id
  static String generateId() =>
      DateTime.now().millisecondsSinceEpoch.toString();

  /// Clear all data (for testing / reset)
  void clearAll() {
    _user     = null;
    _wardrobe = [];
    _events   = [];
    _outfits  = [];
    notifyListeners();
  }
}