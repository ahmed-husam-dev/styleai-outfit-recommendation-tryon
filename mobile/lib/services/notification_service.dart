/// StyleAI — Local Notification Service
///
/// Schedules a push notification 1 hour before each event reminding the user
/// to confirm their outfit.  The notification is automatically cancelled when:
///   • the user confirms an outfit  (logWornOutfit)
///   • the event is deleted         (removeEvent)
///   • the user un-confirms         (clearEventOutfit)
///   • the event date/time changes  (updateEvent — cancel + re-schedule)
library;

import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart'  as tz;
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:styleai/models/event_model.dart';

class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;

  // ─────────────────────────────────────────────
  // INITIALISE  (call once in main())
  // ─────────────────────────────────────────────

  static Future<void> initialize() async {
    if (_initialized) return;

    // Load timezone database
    tz_data.initializeTimeZones();

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission:  true,
      requestBadgePermission:  true,
      requestSoundPermission:  true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS:     iosSettings,
    );

    await _plugin.initialize(initSettings);
    _initialized = true;
    debugPrint('[Notifications] Initialized.');
  }

  // ─────────────────────────────────────────────
  // REQUEST PERMISSION  (iOS / Android 13+)
  // ─────────────────────────────────────────────

  /// Returns true if the OS notification permission is currently granted.
  static Future<bool> isPermissionGranted() async {
    if (Platform.isIOS) {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final settings = await ios?.checkPermissions();
      return settings?.isEnabled ?? false;
    }
    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await android?.areNotificationsEnabled() ?? false;
    }
    return false;
  }

  static Future<bool> requestPermission() async {
    if (Platform.isIOS) {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final granted = await ios?.requestPermissions(
        alert: true, badge: true, sound: true,
      );
      return granted ?? false;
    }
    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await android?.requestNotificationsPermission();
      return granted ?? false;
    }
    return false;
  }

  // ─────────────────────────────────────────────
  // SCHEDULE  (1 hour before event)
  // ─────────────────────────────────────────────

  /// Schedules a "choose your outfit" reminder 1 hour before [event].
  /// Does nothing if the event is within 1 hour or in the past.
  static Future<void> scheduleEventReminder(EventModel event) async {
    if (!_initialized) return;

    final notifTime = _notificationTime(event);
    if (notifTime == null) return;   // past or too soon

    final notifId = _idFor(event.id);

    const androidDetails = AndroidNotificationDetails(
      'styleai_event_reminders',
      'Event Outfit Reminders',
      channelDescription: 'Reminds you to choose an outfit before your event.',
      importance: Importance.high,
      priority:   Priority.high,
      icon:       '@mipmap/ic_launcher',
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS:     iosDetails,
    );

    await _plugin.zonedSchedule(
      notifId,
      '👔 ${event.title} starts in 1 hour',
      "Have you chosen your outfit? Open StyleAI to confirm what you're wearing.",
      notifTime,
      details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );

    debugPrint('[Notifications] Scheduled for event "${event.title}" '
        'at ${notifTime.toString()}');
  }

  // ─────────────────────────────────────────────
  // CANCEL
  // ─────────────────────────────────────────────

  /// Cancels any pending reminder for [eventId].
  static Future<void> cancelEventReminder(String eventId) async {
    if (!_initialized) return;
    await _plugin.cancel(_idFor(eventId));
    debugPrint('[Notifications] Cancelled reminder for event $eventId');
  }

  /// Cancels ALL pending notifications — called when the user disables
  /// notifications in Settings.
  static Future<void> cancelAll() async {
    if (!_initialized) return;
    await _plugin.cancelAll();
    debugPrint('[Notifications] Cancelled all pending reminders.');
  }

  // ─────────────────────────────────────────────
  // HELPERS
  // ─────────────────────────────────────────────

  /// Stable int ID derived from the event document ID.
  static int _idFor(String eventId) =>
      eventId.hashCode.abs() % 2147483647;

  /// Returns the TZDateTime for 1 hour before the event, or null if past/too soon.
  static tz.TZDateTime? _notificationTime(EventModel event) {
    try {
      final parts  = event.startTime.split(':');
      final hour   = int.parse(parts[0]);
      final minute = parts.length > 1 ? int.parse(parts[1]) : 0;

      final local  = tz.local;
      final eventDt = tz.TZDateTime(
        local,
        event.date.year, event.date.month, event.date.day,
        hour, minute,
      );

      final notifDt = eventDt.subtract(const Duration(hours: 1));
      final now     = tz.TZDateTime.now(local);

      if (notifDt.isBefore(now)) return null;   // already past
      return notifDt;
    } catch (_) {
      return null;
    }
  }
}
