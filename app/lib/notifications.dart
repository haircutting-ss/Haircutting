import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Wraps flutter_local_notifications. Real plugin wiring: the plugin is
/// initialised once from main(), and [showTurnNext] posts a real local
/// notification when the customer's turn is next.
///
/// If initialisation fails (for example on a device without notification
/// support), [_ready] stays false and [showTurnNext] silently does nothing —
/// the app never crashes because of notifications.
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
      // Permission state unknown; showTurnNext stays best-effort.
    }
  }

  /// Shows "Your turn is next" for [salonName]. No-op until [init] succeeds.
  Future<void> showTurnNext({required String salonName}) async {
    if (!_ready) return;
    try {
      // Title, body and the Android channel name all follow the UI
      // language (kept in sync by the store's Hindi toggle).
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          'queue',
          hindi ? 'कतार की जानकारी' : 'Queue updates',
          channelDescription: hindi
              ? 'आपकी बारी आने पर बताता है।'
              : 'Tells you when your turn is next.',
          importance: Importance.high,
          priority: Priority.high,
        ),
      );
      // flutter_local_notifications 23: show() takes named arguments only.
      await _plugin.show(
        id: 0,
        title: hindi ? 'आपकी बारी आने वाली है' : 'Your turn is next',
        body: hindi
            ? '$salonName पहुँचो, आपका नंबर आने वाला है।'
            : 'Please head to $salonName, your number is coming up.',
        notificationDetails: details,
      );
    } catch (_) {
      // Notifications must never break booking or the queue.
    }
  }
}
