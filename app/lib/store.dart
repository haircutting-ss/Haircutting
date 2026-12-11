import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'data.dart';
import 'models.dart';
import 'notifications.dart';

/// Where a booking is saved so it survives an app restart.
abstract class BookingPersistence {
  Future<Booking?> loadBooking();
  Future<void> saveBooking(Booking booking);
  Future<void> clearBooking();
}

/// SharedPreferences implementation. Every call is guarded: if the plugin
/// is unavailable (for example in a unit test) it falls back to memory, so
/// booking never crashes the app.
class SharedPreferencesBookingPersistence implements BookingPersistence {
  static const _key = 'saved_booking';

  Booking? _memory;

  @override
  Future<Booking?> loadBooking() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return _memory;
      return Booking.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return _memory;
    }
  }

  @override
  Future<void> saveBooking(Booking booking) async {
    _memory = booking;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(booking.toJson()));
    } catch (_) {
      // Memory copy above is the fallback.
    }
  }

  @override
  Future<void> clearBooking() async {
    _memory = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    } catch (_) {
      // Memory copy above is the fallback.
    }
  }
}

/// Plain in-memory persistence, used by tests.
class MemoryBookingPersistence implements BookingPersistence {
  Booking? _booking;

  @override
  Future<Booking?> loadBooking() async => _booking;

  @override
  Future<void> saveBooking(Booking booking) async {
    _booking = booking;
  }

  @override
  Future<void> clearBooking() async {
    _booking = null;
  }
}

/// Holds all app state. In offline demo mode everything is local; when an
/// [ApiClient] with a base URL is given, bookings, reviews and queue actions
/// go to the backend and the local store is the fallback.
class HaircuttingStore extends ChangeNotifier {
  HaircuttingStore({
    List<Salon>? salons,
    ApiClient? api,
    BookingPersistence? persistence,
    NotificationService? notifications,
  }) : salons = salons ?? sampleSalons(),
       api = api ?? ApiClient(),
       _persistence = persistence ?? SharedPreferencesBookingPersistence(),
       _notifications = notifications ?? NotificationService() {
    _reviews = sampleReviews().map(
      (key, value) => MapEntry(key, List<Review>.of(value)),
    );
    _seedDemoBookings();
  }

  final List<Salon> salons;
  final ApiClient api;
  final BookingPersistence _persistence;
  final NotificationService _notifications;

  Booking? booking;
  bool ratingGiven = false;

  /// Today's bookings per salon, shown in the owner panel. In demo mode
  /// these are seeded from the sample queue and grow as customers book.
  List<Booking> todayBookings = [];

  Map<String, List<Review>> _reviews = {};

  List<Review> reviewsFor(Salon salon) =>
      List.unmodifiable(_reviews[salon.id] ?? const []);

  /// Owner session. Null until the owner logs in.
  String? ownerSalonId;
  String? ownerToken;

  bool get isOwnerLoggedIn => ownerSalonId != null;

  Salon? get ownerSalon {
    final id = ownerSalonId;
    if (id == null) return null;
    try {
      return salonById(id);
    } catch (_) {
      return null;
    }
  }

  /// The user's real GPS position, null until permission is granted.
  Position? userPosition;

  bool get hasRealLocation => userPosition != null;

  Salon salonById(String id) => salons.firstWhere((s) => s.id == id);

  Salon? get bookedSalon =>
      booking == null ? null : salonById(booking!.salonId);

  /// Loads the booking saved on the device (if any) and, when a backend is
  /// configured, refreshes the salon list from it. Safe to call at startup.
  Future<void> init() async {
    booking = await _persistence.loadBooking();
    if (booking != null) ratingGiven = false;
    if (api.isOnline) {
      await refreshFromServer();
    }
    notifyListeners();
  }

  /// Pulls the salon list from the backend. Keeps the demo list on failure.
  Future<void> refreshFromServer() async {
    try {
      final fresh = await api.fetchSalons();
      if (fresh.isEmpty) return;
      salons
        ..clear()
        ..addAll(fresh);
      notifyListeners();
    } catch (_) {
      // Offline or server down: keep the local demo salons.
    }
  }

  /// Pulls reviews for one salon from the backend (demo reviews otherwise).
  Future<void> loadReviews(Salon salon) async {
    if (!api.isOnline) return;
    try {
      _reviews[salon.id] = await api.fetchReviews(salon.id);
      notifyListeners();
    } catch (_) {
      // Keep the local reviews.
    }
  }

  /// Pulls today's bookings for the owner's salon from the backend.
  Future<void> refreshOwnerBookings() async {
    final salon = ownerSalon;
    if (salon == null || !api.isOnline) return;
    try {
      final fresh = await api.fetchSalonBookings(salon.id);
      todayBookings
        ..removeWhere((b) => b.salonId == salon.id)
        ..addAll(fresh);
      notifyListeners();
    } catch (_) {
      // Keep the local booking list.
    }
  }

  /// Fills the owner panel with the customers already in each sample queue.
  void _seedDemoBookings() {
    var index = 0;
    for (final salon in salons) {
      if (salon.currentNumber == 0) continue;
      for (var token = salon.currentNumber; token <= salon.lastToken; token++) {
        final name = demoCustomerNames[index % demoCustomerNames.length];
        index++;
        todayBookings.add(
          Booking(
            salonId: salon.id,
            serviceName:
                salon.services[(token - 1) % salon.services.length].name,
            token: token,
            customerName: name,
            customerPhone: '+91 98XXX XXXXX',
            barber:
                salon.barbers.isEmpty
                    ? ''
                    : salon.barbers[(token - 1) % salon.barbers.length],
            timeSlot: bookingTimeSlots[(token - 1) % bookingTimeSlots.length],
          ),
        );
      }
    }
  }

  // ---------------------------------------------------------------- booking

  /// Books a token at [salon] locally. Returns null when the salon is
  /// closed. The UI validates name/phone before calling; empty values are
  /// allowed here so old callers keep working.
  Booking? book(
    Salon salon,
    SalonService service, {
    String customerName = '',
    String customerPhone = '',
    String barber = '',
    String timeSlot = '',
  }) {
    if (!salon.isOpen) return null;
    salon.lastToken += 1;
    if (salon.currentNumber == 0) {
      salon.currentNumber = salon.lastToken;
    }
    booking = Booking(
      salonId: salon.id,
      serviceName: service.name,
      token: salon.lastToken,
      customerName: customerName.trim(),
      customerPhone: customerPhone.trim(),
      barber: barber,
      timeSlot: timeSlot,
    );
    todayBookings.add(booking!);
    ratingGiven = false;
    _persistence.saveBooking(booking!);
    _checkTurnNotification();
    notifyListeners();
    return booking;
  }

  /// Books through the backend when one is configured, falling back to the
  /// local demo booking when the server cannot be reached.
  Future<Booking?> bookOnline(
    Salon salon,
    SalonService service, {
    required String customerName,
    required String customerPhone,
    required String barber,
    required String timeSlot,
  }) async {
    if (!salon.isOpen) return null;
    if (api.isOnline) {
      try {
        final created = await api.createBooking(
          salonId: salon.id,
          serviceName: service.name,
          barber: barber,
          customerName: customerName,
          customerPhone: customerPhone,
          timeSlot: timeSlot,
        );
        booking = created;
        todayBookings.add(created);
        ratingGiven = false;
        await _persistence.saveBooking(created);
        try {
          final fresh = await api.fetchSalon(salon.id);
          salon.currentNumber = fresh.currentNumber;
          salon.lastToken = fresh.lastToken;
        } catch (_) {
          // Queue numbers stay as they were; the booking itself is saved.
        }
        _checkTurnNotification();
        notifyListeners();
        return created;
      } catch (_) {
        // Server unreachable: fall through to the local booking below.
      }
    }
    return book(
      salon,
      service,
      customerName: customerName,
      customerPhone: customerPhone,
      barber: barber,
      timeSlot: timeSlot,
    );
  }

  Future<void> cancelBooking() async {
    booking = null;
    ratingGiven = false;
    await _persistence.clearBooking();
    notifyListeners();
  }

  // ------------------------------------------------------------- queue moves

  void _markCurrent(Salon salon, String status) {
    for (var i = 0; i < todayBookings.length; i++) {
      final b = todayBookings[i];
      if (b.salonId == salon.id &&
          b.token == salon.currentNumber &&
          b.status == 'waiting') {
        todayBookings[i] = b.copyWith(status: status);
      }
    }
  }

  /// Marks waiting bookings behind the served number as done after a server
  /// refresh (their status is derived from the queue position).
  void _syncBookingsWithQueue(Salon salon) {
    for (var i = 0; i < todayBookings.length; i++) {
      final b = todayBookings[i];
      if (b.salonId == salon.id &&
          b.token < salon.currentNumber &&
          b.status == 'waiting') {
        todayBookings[i] = b.copyWith(status: 'done');
      }
    }
  }

  /// Salon panel action: the current customer is done, call the next number.
  void nextNumber(Salon salon) {
    if (!salon.isOpen || salon.queueEmpty) return;
    _markCurrent(salon, 'done');
    salon.currentNumber += 1;
    _checkTurnNotification();
    notifyListeners();
  }

  /// Salon panel action: skip the current customer, call the next number.
  void skipCurrent(Salon salon) {
    if (!salon.isOpen || salon.queueEmpty) return;
    _markCurrent(salon, 'skipped');
    salon.currentNumber += 1;
    _checkTurnNotification();
    notifyListeners();
  }

  /// Salon panel action: the current customer did not show up.
  void markNoShow(Salon salon) {
    if (!salon.isOpen || salon.queueEmpty) return;
    _markCurrent(salon, 'no-show');
    salon.currentNumber += 1;
    _checkTurnNotification();
    notifyListeners();
  }

  /// Queue action through the backend when configured, otherwise locally.
  /// [action] is 'next', 'skip' or 'no-show'.
  Future<void> queueActionOnline(Salon salon, String action) async {
    if (api.isOnline) {
      try {
        await api.queueAction(salon.id, action);
        final fresh = await api.fetchSalon(salon.id);
        salon.currentNumber = fresh.currentNumber;
        salon.lastToken = fresh.lastToken;
        _syncBookingsWithQueue(salon);
        await refreshOwnerBookings();
        _checkTurnNotification();
        notifyListeners();
        return;
      } catch (_) {
        // Server unreachable: fall through to the local action below.
      }
    }
    switch (action) {
      case 'skip':
        skipCurrent(salon);
      case 'no-show':
        markNoShow(salon);
      default:
        nextNumber(salon);
    }
  }

  void setOpen(Salon salon, bool open) {
    salon.isOpen = open;
    if (!open) {
      salon.currentNumber = 0;
      salon.lastToken = 0;
    }
    if (api.isOnline && isOwnerLoggedIn) {
      api
          .updateSalon(salon.id, {'is_open': open})
          .catchError((_) => null);
    }
    notifyListeners();
  }

  // -------------------------------------------------------------- my booking

  /// People ahead of my token, not counting the person being served now.
  int peopleAhead() {
    final b = booking;
    final salon = bookedSalon;
    if (b == null || salon == null) return 0;
    final ahead = b.token - salon.currentNumber - 1;
    return ahead < 0 ? 0 : ahead;
  }

  bool get isMyTurn {
    final b = booking;
    final salon = bookedSalon;
    return b != null && salon != null && salon.currentNumber == b.token;
  }

  bool get isDone {
    final b = booking;
    final salon = bookedSalon;
    return b != null && salon != null && salon.currentNumber > b.token;
  }

  /// Rough wait in minutes: the person being served plus everyone ahead.
  int estimatedWaitMinutes() {
    if (booking == null || isMyTurn || isDone) return 0;
    final salon = bookedSalon!;
    final service = salon.services.firstWhere(
      (s) => s.name == booking!.serviceName,
      orElse: () => salon.services.first,
    );
    return (peopleAhead() + 1) * service.minutes;
  }

  /// When my turn is 2 numbers away (one person ahead besides the one being
  /// served), tell the customer with a local notification.
  void _checkTurnNotification() {
    if (booking != null && peopleAhead() == 1) {
      _notifications.showTurnNext(
        salonName: bookedSalon?.name ?? 'Salon',
      );
    }
  }

  // ----------------------------------------------------------------- rating

  /// Records a star rating, and a written review when [text] is given.
  void giveRating(int stars, {String text = '', String name = ''}) {
    final salon = bookedSalon;
    if (salon == null || ratingGiven || stars < 1 || stars > 5) return;
    final total = salon.rating * salon.reviewCount + stars;
    salon.reviewCount += 1;
    salon.rating = total / salon.reviewCount;
    ratingGiven = true;
    final trimmed = text.trim();
    if (trimmed.isNotEmpty) {
      _reviews.putIfAbsent(salon.id, () => []).add(
        Review(
          name: name.trim().isEmpty ? 'Customer' : name.trim(),
          stars: stars,
          text: trimmed,
        ),
      );
      if (api.isOnline) {
        unawaited(
          api
              .postReview(
                salon.id,
                stars: stars,
                text: trimmed,
                name: name.trim().isEmpty ? 'Customer' : name.trim(),
              )
              .then((_) {}, onError: (_) {}),
        );
      }
    }
    notifyListeners();
  }

  /// Posts a written review from the salon detail page.
  Future<void> postReview(
    Salon salon, {
    required int stars,
    required String text,
    required String name,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || stars < 1 || stars > 5) return;
    final review = Review(
      name: name.trim().isEmpty ? 'Customer' : name.trim(),
      stars: stars,
      text: trimmed,
    );
    if (api.isOnline) {
      try {
        final posted = await api.postReview(
          salon.id,
          stars: stars,
          text: trimmed,
          name: review.name,
        );
        _reviews.putIfAbsent(salon.id, () => []).add(posted);
      } catch (_) {
        _reviews.putIfAbsent(salon.id, () => []).add(review);
      }
    } else {
      _reviews.putIfAbsent(salon.id, () => []).add(review);
    }
    final total = salon.rating * salon.reviewCount + stars;
    salon.reviewCount += 1;
    salon.rating = total / salon.reviewCount;
    notifyListeners();
  }

  // ------------------------------------------------------------ owner login

  /// Logs the owner in. With a backend, POST /api/auth/login; in offline
  /// demo mode the salon id is the username and the password is "demo1234".
  /// Returns true on success. Only that owner's salon is then visible in
  /// the panel.
  Future<bool> loginOwner(String username, String password) async {
    final name = username.trim();
    if (api.isOnline) {
      try {
        final session = await api.login(name, password);
        ownerToken = session.token;
        ownerSalonId = session.salonId;
        await refreshOwnerBookings();
        notifyListeners();
        return true;
      } catch (_) {
        return false;
      }
    }
    final exists = salons.any((s) => s.id == name);
    if (exists && password == 'demo1234') {
      ownerToken = 'demo-token';
      ownerSalonId = name;
      notifyListeners();
      return true;
    }
    return false;
  }

  void logoutOwner() {
    ownerSalonId = null;
    ownerToken = null;
    api.ownerToken = null;
    notifyListeners();
  }

  // --------------------------------------------------------------- location

  /// Asks for location permission and, when granted, stores the user's real
  /// position so distances are real GPS distances. Never throws and never
  /// crashes when permission is denied or unavailable — the sample distances
  /// are used instead.
  Future<void> refreshLocation() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return;
      }
      final position = await Geolocator.getCurrentPosition();
      userPosition = position;
      notifyListeners();
    } catch (_) {
      // No location: keep the sample distances.
    }
  }

  /// Real GPS distance in km when the user's location is known and the salon
  /// has coordinates, otherwise the sample distance stored on the salon.
  double distanceKmTo(Salon salon) {
    final position = userPosition;
    if (position == null ||
        salon.latitude == null ||
        salon.longitude == null) {
      return salon.distanceKm;
    }
    final metres = Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      salon.latitude!,
      salon.longitude!,
    );
    return metres / 1000;
  }
}
