import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'data.dart';
import 'models.dart';
import 'notifications.dart';

/// Main UI strings in English / Hindi. Only the main screens' main text
/// is translated; salon/service names stay as the salon wrote them.
class AppStrings {
  const AppStrings(this.hindi);

  final bool hindi;

  String get salons => hindi ? 'सैलून' : 'Salons';
  String get myBooking => hindi ? 'मेरी बुकिंग' : 'My booking';
  String get salonOwner => hindi ? 'सैलून मालिक' : 'Salon owner';
  String get nearbySalons => hindi ? 'पास के सैलून' : 'Nearby salons';
  String get heroTitle =>
      hindi ? 'अपना नंबर बुक करो,\nलाइन में मत खड़े रहो' : 'Book your number,\nskip the waiting line';
  String get heroSub => hindi
      ? 'लाइव कतार देखो और अपनी बारी पर पहुँचो।'
      : 'Watch the live queue and reach on your turn.';
  String get searchHint => hindi
      ? 'सैलून, शहर, इलाका या सर्विस खोजो'
      : 'Search salon, city, area or service';
  String get openOnly => hindi ? 'सिर्फ खुले सैलून' : 'Open only';
  String get open => hindi ? 'खुला' : 'Open';
  String get closed => hindi ? 'बंद' : 'Closed';
  String get demoChip => hindi ? 'डेमो · नमूना सैलून' : 'Demo · sample salons';
  String get chooseService => hindi ? 'सर्विस चुनो' : 'Choose a service';
  String get chooseBarber => hindi ? 'बार्बर चुनो' : 'Choose a barber';
  String get yourDetails => hindi ? 'आपकी जानकारी' : 'Your details';
  String get yourName => hindi ? 'आपका नाम' : 'Your name';
  String get phoneNumber => hindi ? 'फ़ोन नंबर' : 'Phone number';
  String get phoneHint => hindi ? '10 अंकों का मोबाइल नंबर' : '10-digit mobile number';
  String get bookMyNumber => hindi ? 'मेरा नंबर बुक करो' : 'Book my number';
  String get booking => hindi ? 'बुक हो रहा है...' : 'Booking...';
  String get salonClosed => hindi ? 'सैलून बंद है' : 'Salon is closed';
  String get nowServing => hindi ? 'अभी चल रहा है' : 'Now serving';
  String get waiting => hindi ? 'इंतज़ार में' : 'Waiting';
  String get nextToken => hindi ? 'अगला टोकन' : 'Next token';
  String get reviews => hindi ? 'रिव्यू' : 'Reviews';
  String get cancelBooking => hindi ? 'बुकिंग रद्द करो' : 'Cancel booking';
  String get clearBooking => hindi ? 'बुकिंग हटाओ' : 'Clear booking';
  String get noBookingYet => hindi ? 'अभी कोई बुकिंग नहीं' : 'No booking yet';
  String get ownerLogin => hindi ? 'सैलून मालिक लॉगिन' : 'Salon owner login';
  String get logIn => hindi ? 'लॉगिन करो' : 'Log in';
  String get logOut => hindi ? 'लॉग आउट' : 'Log out';
  String get addSalon => hindi ? 'अपना सैलून जोड़ो' : 'Add your salon';
  String get todaysBookings => hindi ? 'आज की बुकिंग' : "Today's bookings";
  String get payAtSalon => hindi
      ? 'सैलून पर पैसे दो। एडवांस ज़रूरी नहीं।'
      : 'Pay at the salon. No advance needed.';
  String get retry => hindi ? 'फिर कोशिश करो' : 'Try again';
  String get clearSearch => hindi ? 'खोज साफ़ करो' : 'Clear search';
  String get noSalonFound => hindi ? 'कोई सैलून नहीं मिला' : 'No salon found';
  String get noSalonHint => hindi
      ? 'खोज या फ़िल्टर बदलकर देखो।'
      : 'Try a different search or filter.';
  String get serverUnreachable => hindi
      ? 'सर्वर से संपर्क नहीं हो पाया। इंटरनेट देखकर फिर कोशिश करो — तब तक पुरानी जानकारी दिख रही है।'
      : 'Could not reach the server. Check your internet and try again — showing the last known list meanwhile.';
  String get registering => hindi ? 'सैलून जुड़ रहा है...' : 'Registering...';
  String get anyBarberLabel =>
      hindi ? 'कोई भी बार्बर (जो खाली हो)' : 'Any barber (whoever is free)';
  String get anyBarberHint => hindi
      ? 'सबसे खाली बार्बर अपने आप मिलेगा, नाम बुकिंग पर दिखेगा।'
      : 'The least busy barber is assigned automatically; the name shows on your booking.';
  String get rating4Plus => hindi ? 'रेटिंग 4+' : 'Rating 4+';
  String get priceLowFirst =>
      hindi ? 'कीमत: कम से ज़्यादा' : 'Price: low to high';
  String get priceHighFirst =>
      hindi ? 'कीमत: ज़्यादा से कम' : 'Price: high to low';
  String get nearbyFirst => hindi ? 'पास वाला पहले' : 'Nearby first';
  String get ratingFirst => hindi ? 'रेटिंग ज़्यादा पहले' : 'Top rating first';
  String get clearFilters => hindi ? 'फ़िल्टर साफ़ करो' : 'Clear filters';
  String get listView => hindi ? 'लिस्ट' : 'List';
  String get mapView => hindi ? 'मैप' : 'Map';
  String get emptyNow => hindi ? 'अभी खाली है' : 'Free right now';
  String get shareOnWhatsApp =>
      hindi ? 'WhatsApp पर शेयर करो' : 'Share on WhatsApp';
  String get shareReport =>
      hindi ? 'रिपोर्ट WhatsApp पर शेयर करो' : 'Share report on WhatsApp';
  String get themeLabel => hindi ? 'थीम' : 'Theme';
  String get themeSystem => hindi ? 'फ़ोन जैसा (System)' : 'System';
  String get themeLight => hindi ? 'हल्की (Light)' : 'Light';
  String get themeDark => hindi ? 'गहरी (Dark)' : 'Dark';
}

/// App theme choice, remembered on the device. Mapped to Flutter's
/// ThemeMode in main.dart so this file stays UI-framework light.
enum AppThemeMode { system, light, dark }

/// Result of checking / asking for the device location permission.
enum LocationAccess { granted, serviceOff, denied, deniedForever, unavailable }

/// Checks the location service and permission. When [request] is true and
/// permission has not been decided yet, the system dialog is shown; when
/// false this only reports the current state (no dialog), so screens can
/// show their own "show my location" button first. Never throws.
Future<LocationAccess> ensureLocationAccess({bool request = true}) async {
  try {
    final serviceOn = await Geolocator.isLocationServiceEnabled();
    if (!serviceOn) return LocationAccess.serviceOff;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && request) {
      permission = await Geolocator.requestPermission();
    }
    switch (permission) {
      case LocationPermission.always:
      case LocationPermission.whileInUse:
        return LocationAccess.granted;
      case LocationPermission.deniedForever:
        return LocationAccess.deniedForever;
      case LocationPermission.denied:
      case LocationPermission.unableToDetermine:
        return LocationAccess.denied;
    }
  } catch (_) {
    return LocationAccess.unavailable;
  }
}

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

  /// UI language. Remembered on the device.
  bool hindi = false;
  AppStrings get strings => AppStrings(hindi);

  /// Theme choice. System (follow the phone) until the user picks one;
  /// remembered on the device like the language.
  AppThemeMode themeMode = AppThemeMode.system;

  Timer? _pollTimer;
  bool _polling = false;
  bool _disposed = false;
  Future<void>? _initFuture;
  bool _ownerPanelOpen = false;
  String? _notifiedFor;

  /// Last owner report from the server; null in demo mode (local stats
  /// are computed instead).
  SalonReport? ownerReport;

  /// True when the last salon-list fetch from the backend failed, so the
  /// home screen can show a network banner with a retry button. Always
  /// false in offline demo mode.
  bool serverUnreachable = false;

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
  /// Kept only in memory on this phone — never sent to our server.
  Position? userPosition;

  /// Last known location permission state, for honest UI messages.
  LocationAccess locationAccess = LocationAccess.unavailable;

  bool get hasRealLocation => userPosition != null;

  /// Live GPS updates from the directions screens land here so the home
  /// list distances and sorting stay real while the user walks.
  void updateUserPosition(Position position) {
    userPosition = position;
    locationAccess = LocationAccess.granted;
    notifyListeners();
  }

  Salon salonById(String id) => salons.firstWhere((s) => s.id == id);

  Salon? salonByIdOrNull(String id) {
    for (final salon in salons) {
      if (salon.id == id) return salon;
    }
    return null;
  }

  /// Null when there is no booking OR its salon is no longer in the list
  /// (saved booking from another backend / removed salon). The old code
  /// used salonById() here, so that case threw StateError inside build.
  Salon? get bookedSalon {
    final current = booking;
    return current == null ? null : salonByIdOrNull(current.salonId);
  }

  /// Loads the booking saved on the device (if any) and, when a backend is
  /// configured, refreshes the salon list from it. Startup load. main(), HaircuttingApp and HomeShell all call this;
  /// only the first call does the work, repeats return the same future
  /// (three racing loads could re-fetch salons and clobber a booking
  /// made in between).
  Future<void> init() => _initFuture ??= _init();

  Future<void> _init() async {
    booking = await _persistence.loadBooking();
    if (booking != null) ratingGiven = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      hindi = prefs.getBool('hindi') ?? false;
      themeMode = switch (prefs.getString('theme_mode')) {
        'light' => AppThemeMode.light,
        'dark' => AppThemeMode.dark,
        _ => AppThemeMode.system,
      };
    } catch (_) {
      // Language/theme just stay at their defaults.
    }
    _notifications.hindi = hindi;
    if (api.isOnline) {
      await refreshFromServer();
    }
    _syncPolling();
    notifyListeners();
  }

  Future<void> setHindi(bool value) async {
    hindi = value;
    _notifications.hindi = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('hindi', value);
    } catch (_) {
      // Choice still applies for this session.
    }
  }

  Future<void> setThemeMode(AppThemeMode value) async {
    themeMode = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('theme_mode', value.name);
    } catch (_) {
      // Choice still applies for this session.
    }
  }

  /// Owner panel calls this so polling also runs while it is open.
  void setOwnerPanelOpen(bool open) {
    _ownerPanelOpen = open;
    _syncPolling();
    if (open) {
      refreshOwnerBookings();
      loadOwnerReport();
    }
  }

  /// Live refresh every 5 seconds while a booking is waiting or the
  /// owner panel is open. Demo mode has nothing to poll.
  void _syncPolling() {
    final needed =
        api.isOnline &&
        ((booking != null && booking!.status == 'waiting') ||
            (_ownerPanelOpen && isOwnerLoggedIn));
    if (needed && _pollTimer == null) {
      _pollTimer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => _poll(),
      );
    } else if (!needed) {
      _pollTimer?.cancel();
      _pollTimer = null;
    }
  }

  Future<void> _poll() async {
    // A slow network can outlast the 5s timer; overlapping polls would
    // race on booking/todayBookings. Skip a tick while one is running.
    if (_polling || _disposed) return;
    _polling = true;
    try {
      await _pollOnce();
    } finally {
      _polling = false;
    }
  }

  Future<void> _pollOnce() async {
    await refreshFromServer();
    final current = booking;
    if (current != null && current.id.isNotEmpty) {
      try {
        final fresh = await api.fetchBooking(current.id);
        if (fresh.status != current.status) {
          booking = fresh;
          await _persistence.saveBooking(fresh);
        }
      } catch (_) {
        // Keep the last known booking.
      }
    }
    if (_ownerPanelOpen && isOwnerLoggedIn) {
      await refreshOwnerBookings();
    }
    _checkTurnNotification();
    _syncPolling();
    notifyListeners();
  }

  @override
  void notifyListeners() {
    // Async work (poll, refresh, init) can finish after dispose;
    // ChangeNotifier.notifyListeners asserts in that case in debug.
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _pollTimer?.cancel();
    _pollTimer = null;
    super.dispose();
  }

  /// Pulls the salon list from the backend. Keeps the demo list on failure.
  Future<void> refreshFromServer() async {
    if (!api.isOnline) {
      serverUnreachable = false;
      return;
    }
    try {
      final fresh = await api.fetchSalons();
      serverUnreachable = false;
      if (fresh.isEmpty) {
        notifyListeners();
        return;
      }
      // Merge into the existing objects so open screens (which hold a
      // Salon reference) see the new queue numbers too.
      for (final incoming in fresh) {
        final index = salons.indexWhere((s) => s.id == incoming.id);
        if (index < 0) {
          salons.add(incoming);
        } else {
          final local = salons[index];
          local
            ..isOpen = incoming.isOpen
            ..currentNumber = incoming.currentNumber
            ..lastToken = incoming.lastToken
            ..rating = incoming.rating
            ..reviewCount = incoming.reviewCount
            ..upiId = incoming.upiId
            ..whatsapp = incoming.whatsapp
            ..barberQueues = incoming.barberQueues
            ..services = incoming.services
            ..barbers = incoming.barbers
            ..photoUrl = incoming.photoUrl;
          if (incoming.city.isNotEmpty) local.city = incoming.city;
          if (incoming.area.isNotEmpty) local.area = incoming.area;
          if (incoming.latitude != null) local.latitude = incoming.latitude;
          if (incoming.longitude != null) {
            local.longitude = incoming.longitude;
          }
        }
      }
      notifyListeners();
    } catch (_) {
      // Offline or server down: keep the last known salons and let the
      // home screen show a retry banner.
      serverUnreachable = true;
      notifyListeners();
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
      // services[...] below would divide by zero for a salon with no
      // services (possible from the backend).
      if (salon.currentNumber == 0 || salon.services.isEmpty) continue;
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
          ),
        );
      }
    }
  }

  // ---------------------------------------------------------------- booking

  /// The least busy barber at [salon] right now, or '' when the salon has
  /// no barber list. Uses the backend's per-barber waiting counts when
  /// present, otherwise counts today's waiting bookings on this device.
  /// Ties go to the barber listed first.
  String leastBusyBarber(Salon salon) {
    if (salon.barbers.isEmpty) return '';
    var best = salon.barbers.first;
    var bestWaiting = _waitingFor(salon, best);
    for (final barber in salon.barbers.skip(1)) {
      final waiting = _waitingFor(salon, barber);
      if (waiting < bestWaiting) {
        best = barber;
        bestWaiting = waiting;
      }
    }
    return best;
  }

  int _waitingFor(Salon salon, String barber) {
    final queue = salon.queueForBarber(barber);
    if (queue != null) return queue.waiting;
    return todayBookings
        .where(
          (b) =>
              b.salonId == salon.id &&
              b.barber == barber &&
              b.status == 'waiting' &&
              b.token > salon.currentNumber,
        )
        .length;
  }

  /// Books a token at [salon] locally. Returns null when the salon is
  /// closed. The UI validates name/phone before calling; empty values are
  /// allowed here so old callers keep working.
  ///
  /// [barber] '' or [anyBarber] means "any barber": the least busy one is
  /// assigned here and marked auto-assigned on the booking.
  Booking? book(
    Salon salon,
    SalonService service, {
    String customerName = '',
    String customerPhone = '',
    String barber = '',
    String timeSlot = '',
  }) {
    if (!salon.isOpen) return null;
    final auto = barber.isEmpty || barber == anyBarber;
    final assigned = auto ? leastBusyBarber(salon) : barber;
    salon.lastToken += 1;
    if (salon.currentNumber == 0) {
      salon.currentNumber = salon.lastToken;
    }
    // Keep the assigned barber's queue in step with the new token.
    final queue = assigned.isEmpty ? null : salon.queueForBarber(assigned);
    if (queue != null) {
      queue.waiting += 1;
      if (queue.nextToken <= salon.lastToken) {
        queue.nextToken = salon.lastToken + 1;
      }
      if (queue.nowServing == 0) queue.nowServing = salon.currentNumber;
    }
    booking = Booking(
      salonId: salon.id,
      serviceName: service.name,
      token: salon.lastToken,
      customerName: customerName.trim(),
      customerPhone: customerPhone.trim(),
      barber: assigned,
      timeSlot: timeSlot,
      autoAssigned: auto && assigned.isNotEmpty,
    );
    todayBookings.add(booking!);
    ratingGiven = false;
    _notifiedFor = null;
    _persistence.saveBooking(booking!);
    _checkTurnNotification();
    _syncPolling();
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
    String timeSlot = '',
  }) async {
    if (!salon.isOpen) return null;
    if (api.isOnline) {
      try {
        // 'any' (or '') goes to the backend as-is: it auto-assigns the
        // least busy barber and returns the name + auto_assigned.
        var created = await api.createBooking(
          salonId: salon.id,
          serviceName: service.name,
          barber: barber,
          customerName: customerName,
          customerPhone: customerPhone,
        );
        if ((barber.isEmpty || barber == anyBarber) &&
            (created.barber.isEmpty || created.barber == anyBarber)) {
          // Older backend that did not assign: fill the least busy name
          // locally so My Booking still shows who will cut.
          final assigned = leastBusyBarber(salon);
          if (assigned.isNotEmpty) {
            created = created.copyWith(barber: assigned, autoAssigned: true);
          }
        }
        booking = created;
        todayBookings.add(created);
        ratingGiven = false;
        _notifiedFor = null;
        await _persistence.saveBooking(created);
        try {
          final fresh = await api.fetchSalon(salon.id);
          salon.currentNumber = fresh.currentNumber;
          salon.lastToken = fresh.lastToken;
          salon.barberQueues = fresh.barberQueues;
        } catch (_) {
          // Queue numbers stay as they were; the booking itself is saved.
        }
        _checkTurnNotification();
        _syncPolling();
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

  /// Cancels my booking on the server too (when online), then locally.
  /// Local cancel always happens so the customer is never stuck.
  Future<void> cancelBooking() async {
    final current = booking;
    if (current != null) {
      if (api.isOnline && current.id.isNotEmpty) {
        try {
          await api.cancelBooking(current.id, current.customerPhone);
        } catch (_) {
          // Server unreachable: still cancel on this device.
        }
      }
      for (var i = 0; i < todayBookings.length; i++) {
        final b = todayBookings[i];
        final same = current.id.isNotEmpty
            ? b.id == current.id
            : b.salonId == current.salonId && b.token == current.token;
        if (same && b.status == 'waiting') {
          todayBookings[i] = b.copyWith(status: 'cancelled');
        }
      }
    }
    booking = null;
    ratingGiven = false;
    _notifiedFor = null;
    await _persistence.clearBooking();
    _syncPolling();
    notifyListeners();
  }

  // ------------------------------------------------------------- queue moves

  void _markCurrent(Salon salon, String status, {String barber = ''}) {
    final queue = barber.isEmpty ? null : salon.queueForBarber(barber);
    final current = queue?.nowServing ?? salon.currentNumber;
    for (var i = 0; i < todayBookings.length; i++) {
      final b = todayBookings[i];
      if (b.salonId == salon.id &&
          b.token == current &&
          (barber.isEmpty || b.barber == barber) &&
          b.status == 'waiting') {
        todayBookings[i] = b.copyWith(status: status);
      }
    }
  }

  /// Advances one barber's queue when [barber] has its own queue,
  /// otherwise the salon-level queue. Returns false when empty.
  bool _advance(Salon salon, String status, String barber) {
    if (!salon.isOpen) return false;
    final queue = barber.isEmpty ? null : salon.queueForBarber(barber);
    if (queue != null) {
      if (queue.nowServing == 0) return false;
      _markCurrent(salon, status, barber: barber);
      queue.nowServing += 1;
      if (queue.waiting > 0) queue.waiting -= 1;
      if (queue.nextToken <= queue.nowServing) {
        queue.nextToken = queue.nowServing + 1;
      }
    } else {
      if (salon.queueEmpty) return false;
      _markCurrent(salon, status, barber: barber);
      salon.currentNumber += 1;
      // Salon-level NEXT moves every barber queue with it, so a customer
      // auto-assigned to a barber sees their turn arrive in demo mode.
      for (final q in salon.barberQueues) {
        q.nowServing = salon.currentNumber;
        if (q.waiting > 0) q.waiting -= 1;
        if (q.nextToken <= q.nowServing) q.nextToken = q.nowServing + 1;
      }
    }
    _checkTurnNotification();
    notifyListeners();
    return true;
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
  void nextNumber(Salon salon, {String barber = ''}) =>
      _advance(salon, 'done', barber);

  /// Salon panel action: skip the current customer, call the next number.
  void skipCurrent(Salon salon, {String barber = ''}) =>
      _advance(salon, 'skipped', barber);

  /// Salon panel action: the current customer did not show up.
  void markNoShow(Salon salon, {String barber = ''}) =>
      _advance(salon, 'no-show', barber);

  /// Queue action through the backend when configured, otherwise locally.
  /// [action] is 'next', 'skip' or 'no-show'.
  Future<void> queueActionOnline(
    Salon salon,
    String action, {
    String barber = '',
  }) async {
    if (api.isOnline) {
      try {
        await api.queueAction(salon.id, action, barber: barber);
        final fresh = await api.fetchSalon(salon.id);
        salon.currentNumber = fresh.currentNumber;
        salon.lastToken = fresh.lastToken;
        salon.barberQueues = fresh.barberQueues;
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
        skipCurrent(salon, barber: barber);
      case 'no-show':
        markNoShow(salon, barber: barber);
      default:
        nextNumber(salon, barber: barber);
    }
  }

  void setOpen(Salon salon, bool open) {
    salon.isOpen = open;
    if (!open) {
      salon.currentNumber = 0;
      salon.lastToken = 0;
    }
    if (api.isOnline && isOwnerLoggedIn) {
      // catchError((_) => null) on a Future<void> is type-fragile;
      // then/onError is the safe fire-and-forget form (as in giveRating).
      unawaited(
        api
            .updateSalon(salon.id, {'is_open': open})
            .then((_) {}, onError: (_) {}),
      );
    }
    notifyListeners();
  }

  // -------------------------------------------------------------- my booking

  /// Number being served for my booking: my barber's queue when the
  /// backend sends one, otherwise the salon-level number.
  int get myCurrentNumber {
    final b = booking;
    final salon = bookedSalon;
    if (b == null || salon == null) return 0;
    final queue = b.barber.isEmpty ? null : salon.queueForBarber(b.barber);
    return queue?.nowServing ?? salon.currentNumber;
  }

  /// People ahead of my token, not counting the person being served now.
  int peopleAhead() {
    final b = booking;
    if (b == null || bookedSalon == null) return 0;
    if (myCurrentNumber == 0) {
      // Nobody serving yet: the barber queue's waiting count includes me.
      final queue = b.barber.isEmpty
          ? null
          : bookedSalon?.queueForBarber(b.barber);
      final waiting = queue?.waiting ?? 1;
      return waiting > 0 ? waiting - 1 : 0;
    }
    final ahead = b.token - myCurrentNumber - 1;
    return ahead < 0 ? 0 : ahead;
  }

  bool get isMyTurn {
    final b = booking;
    return b != null &&
        bookedSalon != null &&
        b.status == 'waiting' &&
        myCurrentNumber == b.token;
  }

  bool get isDone {
    final b = booking;
    if (b == null || bookedSalon == null) return false;
    return b.status == 'done' || myCurrentNumber > b.token;
  }

  /// Rough wait in minutes: the person being served plus everyone ahead.
  int estimatedWaitMinutes() {
    final current = booking;
    final salon = bookedSalon;
    if (current == null || salon == null || isMyTurn || isDone) return 0;
    // A salon with no services (backend) made services.first throw here.
    if (salon.services.isEmpty) return 0;
    final service = salon.services.firstWhere(
      (s) => s.name == current.serviceName,
      orElse: () => salon.services.first,
    );
    return (peopleAhead() + 1) * service.minutes;
  }

  /// When my turn is 2 numbers away (one person ahead besides the one being
  /// served), tell the customer with a local notification.
  void _checkTurnNotification() {
    final b = booking;
    if (b == null || isDone || isMyTurn) return;
    // Turn is 2 numbers away (one person ahead). Once per booking, even
    // though polling checks every 5 seconds.
    if (peopleAhead() <= 1) {
      final key = '${b.salonId}:${b.id}:${b.token}';
      if (_notifiedFor == key) return;
      _notifiedFor = key;
      _notifications.showTurnNext(
        salonName: bookedSalon?.name ?? (hindi ? 'सैलून' : 'Salon'),
      );
    }
  }

  // ----------------------------------------------------------------- rating

  /// True when my booking at [salon] is finished, so a review is allowed.
  bool canReview(Salon salon) =>
      booking != null &&
      booking!.salonId == salon.id &&
      isDone &&
      !ratingGiven;

  /// Records a star rating for my finished booking, and a written review
  /// when [text] is given. Online it posts booking_id + phone so the
  /// server can verify the booking really happened.
  void giveRating(int stars, {String text = '', String name = ''}) {
    final salon = bookedSalon;
    final current = booking;
    if (salon == null || current == null || ratingGiven) return;
    if (!isDone || stars < 1 || stars > 5) return;
    final total = salon.rating * salon.reviewCount + stars;
    salon.reviewCount += 1;
    salon.rating = total / salon.reviewCount;
    ratingGiven = true;
    final trimmed = text.trim();
    final displayName = name.trim().isEmpty
        ? (current.customerName.isEmpty
            ? (hindi ? 'ग्राहक' : 'Customer')
            : current.customerName)
        : name.trim();
    if (trimmed.isNotEmpty) {
      _reviews.putIfAbsent(salon.id, () => []).add(
        Review(name: displayName, stars: stars, text: trimmed),
      );
    }
    if (api.isOnline) {
      unawaited(
        api
            .postReview(
              salon.id,
              stars: stars,
              text: trimmed,
              name: displayName,
              bookingId: current.id,
              phone: current.customerPhone,
            )
            .then((_) {}, onError: (_) {}),
      );
    }
    notifyListeners();
  }

  /// Posts a written review from the salon detail page. Only for a
  /// finished booking at this salon. Returns true when accepted.
  Future<bool> postReview(
    Salon salon, {
    required int stars,
    required String text,
    required String name,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || stars < 1 || stars > 5) return false;
    if (!canReview(salon)) return false;
    giveRating(stars, text: trimmed, name: name);
    return true;
  }

  // ---------------------------------------------------------- owner report

  /// Loads today's report from the server. Demo mode keeps ownerReport
  /// null and the panel shows [localReport] instead.
  Future<void> loadOwnerReport() async {
    final salon = ownerSalon;
    if (salon == null || !api.isOnline) return;
    try {
      ownerReport = await api.fetchReport(salon.id);
      notifyListeners();
    } catch (_) {
      // Panel falls back to local stats.
    }
  }

  /// Basic stats from this device's booking list (demo mode / fallback).
  /// Earnings are an estimate from service prices of done bookings;
  /// busiest hour is unknown without server timestamps.
  SalonReport localReport(Salon salon) {
    final list = todayBookings.where((b) => b.salonId == salon.id).toList();
    int count(String status) => list.where((b) => b.status == status).length;
    var earnings = 0;
    for (final b in list.where((b) => b.status == 'done')) {
      for (final service in salon.services) {
        if (service.name == b.serviceName) earnings += service.price;
      }
    }
    final seen = <String>{};
    var repeat = 0;
    for (final b in list) {
      final key = normalizeIndianPhone(b.customerPhone);
      if (key.isEmpty) continue;
      if (!seen.add(key)) repeat += 1;
    }
    return SalonReport(
      total: list.length,
      done: count('done'),
      noShow: count('no-show'),
      cancelled: count('cancelled'),
      estimatedEarnings: earnings,
      busiestHour: '—',
      repeatCustomers: repeat,
    );
  }

  // --------------------------------------------------------- salon register

  /// Registers a new salon. Online: POST /api/salons/register. Demo:
  /// adds it to the local list so the owner can try the panel.
  /// Returns an error message, or null on success.
  Future<String?> registerSalon({
    required String name,
    required String area,
    String city = '',
    required String phone,
    required String username,
    required String password,
    String upiId = '',
    double? latitude,
    double? longitude,
  }) async {
    if (name.trim().length < 2) {
      return hindi ? 'सैलून का नाम लिखो।' : 'Please enter the salon name.';
    }
    if (validateCustomerPhone(phone) != null) {
      return hindi
          ? 'सही 10 अंकों का मोबाइल नंबर लिखो।'
          : 'Please enter a valid 10-digit phone number.';
    }
    if (username.trim().isEmpty || password.isEmpty) {
      return hindi
          ? 'यूज़रनेम और पासवर्ड चुनो।'
          : 'Please choose a username and password.';
    }
    if (api.isOnline) {
      try {
        final created = await api.registerSalon({
          'name': name.trim(),
          'area': area.trim(),
          'city': city.trim(),
          'phone': phone.trim(),
          'username': username.trim(),
          'password': password,
          if (upiId.trim().isNotEmpty) 'upi_id': upiId.trim(),
          // Only sent when the owner tapped "use my current location".
          if (latitude != null) 'latitude': latitude,
          if (longitude != null) 'longitude': longitude,
        });
        if (created != null &&
            !salons.any((s) => s.id == created.id)) {
          salons.add(created);
        }
        await refreshFromServer();
        notifyListeners();
        return null;
      } catch (_) {
        return hindi
            ? 'सैलून नहीं जुड़ पाया। फिर कोशिश करो।'
            : 'Could not register. Please try again.';
      }
    }
    final id = username.trim().toLowerCase();
    if (salons.any((s) => s.id == id)) {
      return hindi
          ? 'ये यूज़रनेम पहले से लिया हुआ है।'
          : 'That username is already taken.';
    }
    salons.add(
      Salon(
        id: id,
        name: name.trim(),
        area: area.trim(),
        city: city.trim(),
        distanceKm: 0,
        rating: 0,
        reviewCount: 0,
        phone: phone.trim(),
        isOpen: true,
        currentNumber: 0,
        lastToken: 0,
        latitude: latitude,
        longitude: longitude,
        upiId: upiId.trim(),
        services: const [
          SalonService(name: 'Haircut', price: 150, minutes: 20),
        ],
      ),
    );
    notifyListeners();
    return null;
  }

  // ------------------------------------------------------------ owner login

  /// Logs the owner in. With a backend, POST /api/auth/login; in offline
  /// demo mode the salon id is the username. Returns true on success.
  /// Only that owner's salon is then visible in the panel.
  Future<bool> loginOwner(String username, String password) async {
    final name = username.trim();
    if (api.isOnline) {
      try {
        final session = await api.login(name, password);
        ownerToken = session.token;
        ownerSalonId = session.salonId;
        await refreshOwnerBookings();
        await loadOwnerReport();
        _syncPolling();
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
      _syncPolling();
      notifyListeners();
      return true;
    }
    return false;
  }

  void logoutOwner() {
    ownerSalonId = null;
    ownerToken = null;
    ownerReport = null;
    api.ownerToken = null;
    _syncPolling();
    notifyListeners();
  }

  // --------------------------------------------------------------- location

  /// Asks for location permission (only when the user taps a location
  /// button) and, when granted, stores the real position so distances and
  /// sorting are real GPS values. Returns the access state so the UI can
  /// explain denied / service-off instead of silently keeping samples.
  Future<LocationAccess> refreshLocation() async {
    final access = await ensureLocationAccess();
    locationAccess = access;
    if (access != LocationAccess.granted) {
      notifyListeners();
      return access;
    }
    try {
      userPosition = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          // Without a limit this can hang forever indoors and the
          // "My location" spinner never stops.
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (_) {
      locationAccess = LocationAccess.unavailable;
    }
    notifyListeners();
    return locationAccess;
  }

  /// Owner sets the salon's public map location (captured on the owner's
  /// own tap, with a note that it becomes public). Saved locally at once;
  /// sent to the backend when one is configured.
  Future<void> updateSalonLocation(
    Salon salon,
    double latitude,
    double longitude,
  ) async {
    salon.latitude = latitude;
    salon.longitude = longitude;
    notifyListeners();
    if (api.isOnline) {
      try {
        await api.updateSalon(salon.id, {
          'latitude': latitude,
          'longitude': longitude,
        });
      } catch (_) {
        // Local value stays; next server refresh may overwrite it.
      }
    }
  }

  /// Owner corrects the salon's city / area (shown on cards and used by
  /// city search). Saved locally at once; sent to the backend when one
  /// is configured. Returns an error message, or null on success.
  Future<String?> updateSalonPlace(
    Salon salon, {
    required String city,
    required String area,
  }) async {
    salon.city = city.trim();
    salon.area = area.trim();
    notifyListeners();
    if (api.isOnline) {
      try {
        await api.updateSalon(salon.id, {
          'city': salon.city,
          'area': salon.area,
        });
      } catch (_) {
        return hindi
            ? 'शहर/इलाका इस फ़ोन पर बदल गया, server पर नहीं गया। Internet देखकर फिर save करो।'
            : 'City/area changed on this phone but not saved to the server. Check internet and save again.';
      }
    }
    return null;
  }

  /// Owner sets the salon photo: an http(s) image URL, a data URI
  /// (data:image/jpeg|png|webp;base64,... up to ~200 KB), or '' to remove
  /// the photo. Returns an error message, or null on success. Saved
  /// locally at once; sent to the backend when one is configured.
  /// Picking from the phone gallery needs a new dependency, so for now
  /// the owner pastes a URL (the website can upload a photo instead).
  Future<String?> updateSalonPhoto(Salon salon, String photoUrl) async {
    final value = photoUrl.trim();
    if (value.isNotEmpty) {
      final isHttp =
          value.startsWith('http://') || value.startsWith('https://');
      final isDataUri =
          value.startsWith('data:image/jpeg;base64,') ||
          value.startsWith('data:image/png;base64,') ||
          value.startsWith('data:image/webp;base64,');
      if (!isHttp && !isDataUri) {
        return hindi
            ? 'फ़ोटो का सही लिंक (https://...) डालो।'
            : 'Please paste a valid photo link (https://...).';
      }
      // ~200 KB of image is ~267k base64 characters; allow a little slack.
      if (isDataUri && value.length > 300000) {
        return hindi
            ? 'फ़ोटो बहुत बड़ी है (200 KB से छोटी रखो)।'
            : 'Photo is too large (keep it under 200 KB).';
      }
    }
    salon.photoUrl = value;
    notifyListeners();
    if (api.isOnline) {
      try {
        await api.updateSalon(salon.id, {'photo_url': value});
      } catch (_) {
        return hindi
            ? 'फ़ोटो इस फ़ोन पर लग गई, server पर नहीं गई। Internet देखकर फिर save करो।'
            : 'Photo set on this phone but not saved to the server. Check internet and save again.';
      }
    }
    return null;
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
