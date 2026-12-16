import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Wraps flutter_local_notifications. Real plugin wiring: the plugin is
/// initialised once from main(), and [showTurnNear] / [showTurnNow]
/// post real local notifications when the turn is 2-3 away and when
/// it arrives.
///
/// If initialisation fails (for example on a device without notification
/// support), [_ready] stays false and the show calls silently do
/// nothing — the app never crashes because of notifications.
class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _ready = false;
  bool _permissionAsked = false;

  /// UI language, kept in sync by the store so the notification text
  /// follows the Hindi/English toggle.
  bool hindi = false;

  /// True after [init] succeeded.
  bool get isReady => _ready;

  Future<void> init() async {
    try {
      const androidSettings = AndroidInitializationSettings(
        '@mipmap/ic_launcher',
      );
      await _plugin.initialize(
        settings: const InitializationSettings(android: androidSettings),
      );
      // Permission is NOT requested here: init runs before the first
      // frame, and a permission dialog on cold start (before the
      // user has booked anything) is exactly what makes people tap
      // "Don't allow". ensurePermission() asks after a booking.
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  /// Asks for the Android 13+ notification permission, once. Called
  /// after a booking is made, when the reason is obvious. Never throws.
  Future<void> ensurePermission() async {
    if (!_ready || _permissionAsked) return;
    _permissionAsked = true;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    } catch (_) {
      // Permission state unknown; notifications stay best-effort.
    }
  }

  NotificationDetails get _details => NotificationDetails(
    android: AndroidNotificationDetails(
      'queue',
      hindi ? 'कतार की जानकारी' : 'Queue updates',
      channelDescription: hindi
          ? 'आपकी बारी आने पर बताता है।'
          : 'Tells you when your turn is near.',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  /// Turn is 2-3 people away: head to the salon now.
  Future<void> showTurnNear({
    required String salonName,
    required int peopleAhead,
  }) async {
    if (!_ready) return;
    try {
      // flutter_local_notifications 23: show() takes named arguments only.
      await _plugin.show(
        id: 0,
        title: hindi ? 'आपकी बारी पास है' : 'Your turn is near',
        body: hindi
            ? '$salonName में आपसे आगे $peopleAhead लोग हैं। अब निकलो।'
            : '$peopleAhead people ahead of you at $salonName. Head there now.',
        notificationDetails: _details,
      );
    } catch (_) {
      // Notifications must never break booking or the queue.
    }
  }

  /// The turn has arrived.
  Future<void> showTurnNow({required String salonName}) async {
    if (!_ready) return;
    try {
      await _plugin.show(
        id: 1,
        title: hindi ? 'आपकी बारी आ गई!' : 'Your turn now!',
        body: hindi
            ? '$salonName में आपका नंबर चल रहा है। अंदर जाओ।'
            : 'Your number is being served at $salonName. Please go in.',
        notificationDetails: _details,
      );
    } catch (_) {
      // Notifications must never break booking or the queue.
    }
  }
}
