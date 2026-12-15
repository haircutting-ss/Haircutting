import 'dart:async';
import 'dart:convert';
import 'dart:math';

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
  String get themeSystem => hindi ? 'फ़ोन जैसा' : 'System';
  String get themeLight => hindi ? 'हल्की' : 'Light';
  String get themeDark => hindi ? 'गहरी' : 'Dark';
  String get favourites => hindi ? 'पसंदीदा' : 'Favourites';
  String get bookingHistory => hindi ? 'पुरानी बुकिंग' : 'Booking history';
  String get rebook => hindi ? 'फिर बुक करो' : 'Rebook';
  String get total => hindi ? 'कुल' : 'Total';
  String get verified => hindi ? 'जाँचा हुआ सैलून' : 'Verified salon';
  String get queuePaused =>
      hindi ? 'नए नंबर थोड़ी देर बंद हैं' : 'New tokens paused for a while';
  String get proofCode => hindi ? 'प्रूफ़ कोड' : 'Proof code';
  String get proofCodeHint => hindi
      ? 'बुकिंग पर मिला कोड (माँगा जाए तो डालो)'
      : 'Code from your booking (only if asked)';
  String get historyProofNeeded => hindi
      ? 'सुरक्षा के लिए बुकिंग पर मिला प्रूफ़ कोड डालो, फिर "दिखाओ" दबाओ। इस फ़ोन पर सेव बुकिंग नीचे दिख रही है।'
      : 'For safety, enter the proof code from your booking, then tap "Show". Bookings saved on this phone are shown below.';
  String get ownerQueueTab => hindi ? 'कतार' : 'Queue';
  String get ownerSalonTab => hindi ? 'सैलून' : 'Salon';
  String get ownerReportTab => hindi ? 'रिपोर्ट' : 'Report';
  String get ownerSettingsTab => hindi ? 'सेटिंग' : 'Settings';
  String get whatsappNumberLabel =>
      hindi ? 'WhatsApp नंबर' : 'WhatsApp number';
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

  /// Favourite salon ids, remembered on this device.
  final Set<String> favouriteIds = {};

  bool isFavourite(Salon salon) => favouriteIds.contains(salon.id);

  /// History currently shown (for the last phone asked). The full
  /// on-device list is [_localHistory]; filtering for one phone must
  /// not throw another phone's entries away.
  List<Booking> bookingHistory = [];
  List<Booking> _localHistory = [];

  /// Proof codes by server booking id, kept in SharedPreferences so
  /// history/detail requests can prove ownership even after the
  /// history list is trimmed. Only this device's own bookings.
  final Map<String, String> _proofCodes = {};

  /// True after the backend answered history with 401/403: the UI
  /// shows the proof-code field instead of an error/crash.
  bool historyProofRequired = false;

  String proofCodeFor(Booking booking) => booking.proofCode.isNotEmpty
      ? booking.proofCode
      : (_proofCodes[booking.id] ?? '');

  /// Last phone used for booking/history, remembered for the history tab.
  String customerPhone = '';

  /// Recovery code from the register call that just finished. The UI
  /// shows it once, then clears it; it is never stored on the device.
  String lastRecoveryCode = '';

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

  /// Last server rejection the UI should show verbatim-ish (duplicate
  /// booking, queue action refused, login rate-limited...). Set when
  /// the backend answered with an error; null otherwise.
  String? lastActionError;

  /// Salon id the last successful registration created (the backend
  /// slugifies the chosen username, so this can differ from what was
  /// typed). The login form prefills this, not the raw typing.
  String lastRegisteredSalonId = '';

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
      favouriteIds.addAll(prefs.getStringList('favourite_salons') ?? const []);
      customerPhone = prefs.getString('customer_phone') ?? '';
      final rawHistory = prefs.getString('booking_history');
      if (rawHistory != null) {
        final decoded = jsonDecode(rawHistory);
        if (decoded is List) {
          _localHistory = decoded
              .whereType<Map>()
              .map(
                (m) => Booking.fromJson(
                  m.map((k, v) => MapEntry(k.toString(), v)),
                ),
              )
              .toList();
        }
      }
      final rawProof = prefs.getString('proof_codes');
      if (rawProof != null) {
        final decodedProof = jsonDecode(rawProof);
        if (decodedProof is Map) {
          decodedProof.forEach((k, v) {
            if (v.toString().isNotEmpty) _proofCodes[k.toString()] = v.toString();
          });
        }
      }
      themeMode = switch (prefs.getString('theme_mode')) {
        'light' => AppThemeMode.light,
        'dark' => AppThemeMode.dark,
        _ => AppThemeMode.system,
      };
    } catch (_) {
      // Language/theme just stay at their defaults.
    }
    for (final entry in _localHistory) {
      if (entry.id.isNotEmpty && entry.proofCode.isNotEmpty) {
        _proofCodes[entry.id] = entry.proofCode;
      }
    }
    if (booking != null &&
        booking!.id.isNotEmpty &&
        booking!.proofCode.isNotEmpty) {
      _proofCodes[booking!.id] = booking!.proofCode;
    }
    bookingHistory = List.of(_localHistory);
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
      final salon = ownerSalon;
      if (salon != null) loadReviews(salon);
    }
  }

  /// Live refresh every 5 seconds while a booking is waiting or the
  /// owner panel is open. Demo mode has nothing to poll.
  void _syncPolling() {
    final needed =
        api.isOnline &&
        ((booking != null &&
                (booking!.status == 'waiting' ||
                    booking!.status == 'serving')) ||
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
        final fresh = await api.fetchBooking(
          current.id,
          phone: current.customerPhone,
          proofCode: proofCodeFor(current),
        );
        if (fresh.status != current.status) {
          booking = fresh;
          await _persistence.saveBooking(fresh);
          _upsertHistory(fresh);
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
      // Replace the list with the server's, reusing the existing
      // objects for salons that are still there so open screens
      // (which hold a Salon reference) see the new queue numbers.
      // The old merge-only version never removed anything, so the
      // six sample salons stayed on screen forever next to the real
      // ones once a backend was configured.
      final merged = <Salon>[];
      for (final incoming in fresh) {
        final index = salons.indexWhere((s) => s.id == incoming.id);
        if (index < 0) {
          merged.add(incoming);
        } else {
          final local = salons[index];
          local
            ..name = incoming.name
            ..phone = incoming.phone
            ..openTime = incoming.openTime
            ..closeTime = incoming.closeTime
            ..isOpen = incoming.isOpen
            ..manualIsOpen = incoming.manualIsOpen
            ..currentNumber = incoming.currentNumber
            ..lastToken = incoming.lastToken
            ..rating = incoming.rating
            ..reviewCount = incoming.reviewCount
            ..upiId = incoming.upiId
            ..whatsapp = incoming.whatsapp
            ..barberQueues = incoming.barberQueues
            ..services = incoming.services
            ..barbers = incoming.barbers
            ..photoUrl = incoming.photoUrl
            ..gallery = incoming.gallery
            ..amenities = incoming.amenities
            ..languages = incoming.languages
            ..offer = incoming.offer
            ..weeklyHours = incoming.weeklyHours
            ..holidays = incoming.holidays
            ..queuePaused = incoming.queuePaused
            ..verified = incoming.verified;
          if (incoming.city.isNotEmpty) local.city = incoming.city;
          if (incoming.area.isNotEmpty) local.area = incoming.area;
          if (incoming.latitude != null) local.latitude = incoming.latitude;
          if (incoming.longitude != null) {
            local.longitude = incoming.longitude;
          }
          merged.add(local);
        }
      }
      salons
        ..clear()
        ..addAll(merged);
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

  // ------------------------------------------------------- favourite/history

  Future<void> toggleFavourite(Salon salon) async {
    if (!favouriteIds.remove(salon.id)) {
      favouriteIds.add(salon.id);
    }
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('favourite_salons', favouriteIds.toList());
    } catch (_) {
      // Choice still applies for this session.
    }
  }

  String _historyKey(Booking b) => b.id.isNotEmpty
      ? 'id:${b.id}'
      : '${b.salonId}:${b.token}:${normalizeIndianPhone(b.customerPhone)}';

  /// Keeps [bookingHistory] + its saved copy in step with a booking that
  /// was just made / cancelled / finished. Demo history lives here;
  /// online it is a cache under the server history.
  void _upsertHistory(Booking entry) {
    if (entry.id.isNotEmpty && entry.proofCode.isNotEmpty) {
      _proofCodes[entry.id] = entry.proofCode;
    }
    final stamped = entry.createdAt.isEmpty
        ? entry.copyWith(createdAt: DateTime.now().toIso8601String())
        : entry;
    final key = _historyKey(stamped);
    _localHistory.removeWhere((b) => _historyKey(b) == key);
    _localHistory.insert(0, stamped);
    if (_localHistory.length > 50) {
      _localHistory = _localHistory.sublist(0, 50);
    }
    bookingHistory.removeWhere((b) => _historyKey(b) == key);
    bookingHistory.insert(0, stamped);
    unawaited(_saveHistory());
  }

  Future<void> _saveHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'booking_history',
        jsonEncode(_localHistory.map((b) => b.toJson()).toList()),
      );
      if (customerPhone.isNotEmpty) {
        await prefs.setString('customer_phone', customerPhone);
      }
      await prefs.setString('proof_codes', jsonEncode(_proofCodes));
    } catch (_) {
      // History just stays in memory for this session.
    }
  }

  /// Loads past bookings for [phone]. Online: GET bookings/history.
  /// Demo / server down: this device's saved history for that phone.
  /// Returns an error message, or null on success.
  Future<String?> loadBookingHistory(
    String phone, {
    String proofCode = '',
  }) async {
    final trimmed = phone.trim();
    if (validateCustomerPhone(trimmed) != null) {
      return hindi
          ? 'सही 10 अंकों का मोबाइल नंबर लिखो।'
          : 'Please enter a valid 10-digit phone number.';
    }
    customerPhone = trimmed;
    if (api.isOnline) {
      // Proof: what the customer typed, else the newest code this
      // device holds for this phone (its own last booking).
      var code = proofCode.trim();
      if (code.isEmpty) {
        for (final entry in _localHistory) {
          if (normalizeIndianPhone(entry.customerPhone) ==
                  normalizeIndianPhone(trimmed) &&
              proofCodeFor(entry).isNotEmpty) {
            code = proofCodeFor(entry);
            break;
          }
        }
      }
      try {
        final fresh = await api.fetchBookingHistory(
          normalizeIndianPhone(trimmed),
          proofCode: code,
        );
        historyProofRequired = false;
        // Server list first; keep any local-only entries (demo bookings
        // made while the server was down) that it does not know.
        final serverKeys = fresh.map(_historyKey).toSet();
        bookingHistory = [
          ...fresh,
          ..._localHistory.where(
            (b) =>
                !serverKeys.contains(_historyKey(b)) &&
                normalizeIndianPhone(b.customerPhone) ==
                    normalizeIndianPhone(trimmed),
          ),
        ];
        for (final entry in fresh) {
          _localHistory.removeWhere(
            (b) => _historyKey(b) == _historyKey(entry),
          );
          _localHistory.insert(0, entry);
        }
        for (final entry in fresh) {
          if (entry.id.isNotEmpty && entry.proofCode.isNotEmpty) {
            _proofCodes[entry.id] = entry.proofCode;
          }
        }
        unawaited(_saveHistory());
        notifyListeners();
        return null;
      } on ApiException catch (e) {
        if (e.statusCode == 401 || e.statusCode == 403) {
          // Backend wants proof of ownership. Show this device's own
          // saved history and let the UI ask for the code — no crash,
          // no other customer's data.
          historyProofRequired = true;
          final digits = normalizeIndianPhone(trimmed);
          bookingHistory = _localHistory
              .where((b) => normalizeIndianPhone(b.customerPhone) == digits)
              .toList();
          notifyListeners();
          return strings.historyProofNeeded;
        }
        // Other server/network failure: local copy below.
      } catch (_) {
        // Fall through to the local copy below.
      }
    }
    final digits = normalizeIndianPhone(trimmed);
    bookingHistory = _localHistory
        .where((b) => normalizeIndianPhone(b.customerPhone) == digits)
        .toList();
    notifyListeners();
    return null;
  }

  /// Customer reports a salon. Online it goes to the backend; in demo
  /// mode it is accepted locally so the flow can be tried. Returns an
  /// error message, or null on success.
  Future<String?> reportSalon(
    Salon salon, {
    required String reason,
    String details = '',
  }) async {
    if (reason.trim().isEmpty) {
      return hindi ? 'वजह चुनो।' : 'Please choose a reason.';
    }
    if (api.isOnline) {
      try {
        await api.reportSalon(
          salon.id,
          reason: reason.trim(),
          details: details,
          phone: customerPhone,
        );
      } catch (_) {
        return hindi
            ? 'रिपोर्ट नहीं गई। Internet देखकर फिर कोशिश करो।'
            : 'Report did not go. Check internet and try again.';
      }
    }
    return null;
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
              (b.status == 'waiting' || b.status == 'serving') &&
              b.token > salon.currentNumber,
        )
        .length;
  }

  String _newProofCode() {
    final random = Random.secure();
    const chars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    return List.generate(6, (_) => chars[random.nextInt(chars.length)])
        .join();
  }

  /// Creates a local (demo) booking and puts it in today's list. Does
  /// not touch [booking] — walk-ins use this too. Null when the salon
  /// is closed, paused, on holiday, or no service is chosen.
  Booking? _createLocalBooking(
    Salon salon,
    List<SalonService> chosen, {
    required String customerName,
    required String customerPhone,
    required String barber,
    String note = '',
    String styleLink = '',
    bool isWalkIn = false,
    String timeSlot = '',
  }) {
    // Walk-ins are the owner's call even on a holiday (he is at the
    // shop); customer booking stays off that day.
    if (!salon.isOpen ||
        salon.queuePaused ||
        (salon.isHolidayToday && !isWalkIn)) {
      return null;
    }
    if (chosen.isEmpty) return null;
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
    final subtotal = chosen.fold<int>(0, (sum, s) => sum + s.price);
    final created = Booking(
      salonId: salon.id,
      salonName: salon.name,
      serviceName: chosen.map((s) => s.name).join(' + '),
      services: chosen.map((s) => s.name).toList(),
      token: salon.lastToken,
      customerName: customerName.trim(),
      customerPhone: customerPhone.trim(),
      barber: assigned,
      timeSlot: timeSlot,
      autoAssigned: auto && assigned.isNotEmpty,
      note: note.trim(),
      styleLink: styleLink.trim(),
      totalPrice: salon.priceAfterOffer(subtotal),
      estMinutes: chosen.fold<int>(0, (sum, s) => sum + s.minutes),
      proofCode: _newProofCode(),
      createdAt: DateTime.now().toIso8601String(),
      isWalkIn: isWalkIn,
    );
    todayBookings.add(created);
    return created;
  }

  /// Books a token at [salon] locally. Returns null when the salon is
  /// closed / paused / on holiday. The UI validates name/phone before
  /// calling; empty values are allowed here so old callers keep working.
  ///
  /// [services] is the full multi-service choice; when omitted the single
  /// [service] is booked (old callers). [barber] '' or [anyBarber] means
  /// "any barber": the least busy one is assigned and marked auto-assigned.
  Booking? book(
    Salon salon,
    SalonService service, {
    String customerName = '',
    String customerPhone = '',
    String barber = '',
    String timeSlot = '',
    List<SalonService>? services,
    String note = '',
    String styleLink = '',
  }) {
    final created = _createLocalBooking(
      salon,
      services ?? [service],
      customerName: customerName,
      customerPhone: customerPhone,
      barber: barber,
      note: note,
      styleLink: styleLink,
      timeSlot: timeSlot,
    );
    if (created == null) return null;
    booking = created;
    if (customerPhone.trim().isNotEmpty) {
      this.customerPhone = customerPhone.trim();
    }
    ratingGiven = false;
    _notifiedFor = null;
    _persistence.saveBooking(created);
    _upsertHistory(created);
    // Ask for notification permission now that there is a booking
    // worth alerting about (not on cold start).
    unawaited(_notifications.ensurePermission());
    _checkTurnNotification();
    _syncPolling();
    notifyListeners();
    return created;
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
    List<SalonService>? services,
    String note = '',
    String styleLink = '',
  }) async {
    if (!salon.isOpen || salon.queuePaused || salon.isHolidayToday) {
      return null;
    }
    final chosen = services ?? [service];
    if (chosen.isEmpty) return null;
    if (api.isOnline) {
      try {
        // 'any' (or '') goes to the backend as-is: it auto-assigns the
        // least busy barber and returns the name + auto_assigned.
        final subtotal = chosen.fold<int>(0, (sum, s) => sum + s.price);
        final total = salon.priceAfterOffer(subtotal);
        final est = chosen.fold<int>(0, (sum, s) => sum + s.minutes);
        var created = await api.createBooking(
          salonId: salon.id,
          serviceName: chosen.map((s) => s.name).join(' + '),
          services: chosen.map((s) => s.name).toList(),
          barber: barber,
          customerName: customerName,
          customerPhone: customerPhone,
          note: note,
          styleLink: styleLink,
        );
        // Fill anything an older backend did not echo back, so the token
        // screen still shows services / total / time. Proof code is NOT
        // invented online — only the server's code can be verified.
        created = created.copyWith(
          services: created.services.isNotEmpty
              ? created.services
              : chosen.map((s) => s.name).toList(),
          note: created.note.isNotEmpty ? created.note : note.trim(),
          styleLink:
              created.styleLink.isNotEmpty ? created.styleLink : styleLink.trim(),
          totalPrice: created.totalPrice > 0 ? created.totalPrice : total,
          estMinutes: created.estMinutes > 0 ? created.estMinutes : est,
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
        lastActionError = null;
        this.customerPhone = customerPhone.trim();
        todayBookings.add(created);
        ratingGiven = false;
        _notifiedFor = null;
        await _persistence.saveBooking(created);
        _upsertHistory(created);
        try {
          final fresh = await api.fetchSalon(salon.id);
          salon.currentNumber = fresh.currentNumber;
          salon.lastToken = fresh.lastToken;
          salon.barberQueues = fresh.barberQueues;
          salon.queuePaused = fresh.queuePaused;
        } catch (_) {
          // Queue numbers stay as they were; the booking itself is saved.
        }
        unawaited(_notifications.ensurePermission());
        _checkTurnNotification();
        _syncPolling();
        notifyListeners();
        return created;
      } on ApiException catch (e) {
        if (e.isServerReply) {
          // The server said no (duplicate active booking, salon
          // closed/paused, bad service...). Making a local token
          // here would show a number the salon never issued.
          lastActionError = e.message;
          notifyListeners();
          return null;
        }
        // Server unreachable: fall through to the local booking below.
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
      services: chosen,
      note: note,
      styleLink: styleLink,
    );
  }

  /// Owner adds a walk-in customer at the shop. Returns the booking and
  /// an error message; exactly one of them is non-null.
  Future<(Booking?, String?)> addWalkIn(
    Salon salon, {
    required String customerName,
    String customerPhone = '',
    required List<SalonService> services,
    String barber = '',
    String note = '',
  }) async {
    if (customerName.trim().length < 2) {
      return (
        null,
        hindi ? 'ग्राहक का नाम लिखो।' : 'Please enter the customer name.',
      );
    }
    if (services.isEmpty) {
      return (null, hindi ? 'सर्विस चुनो।' : 'Please choose a service.');
    }
    if (!salon.isOpen) {
      return (null, hindi ? 'सैलून बंद है।' : 'Salon is closed.');
    }
    if (salon.queuePaused) {
      return (
        null,
        hindi
            ? 'कतार रुकी हुई है — पहले pause हटाओ।'
            : 'Queue is paused — unpause it first.',
      );
    }
    if (api.isOnline) {
      try {
        var created = await api.addWalkIn(
          salon.id,
          customerName: customerName,
          customerPhone: customerPhone,
          services: services.map((s) => s.name).toList(),
          barber: barber,
          note: note,
        );
        if (created.services.isEmpty) {
          created = created.copyWith(
            services: services.map((s) => s.name).toList(),
          );
        }
        todayBookings.add(created);
        try {
          final fresh = await api.fetchSalon(salon.id);
          salon.currentNumber = fresh.currentNumber;
          salon.lastToken = fresh.lastToken;
          salon.barberQueues = fresh.barberQueues;
        } catch (_) {
          // Booking is saved; queue numbers refresh on the next poll.
        }
        notifyListeners();
        return (created, null);
      } on ApiException catch (e) {
        if (e.isServerReply) {
          return (null, e.message);
        }
        // Server unreachable: fall through to the local walk-in below.
      } catch (_) {
        // Server unreachable: fall through to the local walk-in below.
      }
    }
    final created = _createLocalBooking(
      salon,
      services,
      customerName: customerName,
      customerPhone: customerPhone,
      barber: barber,
      note: note,
      isWalkIn: true,
    );
    if (created == null) {
      return (
        null,
        hindi ? 'वॉक-इन नहीं जुड़ा।' : 'Walk-in could not be added.',
      );
    }
    notifyListeners();
    return (created, null);
  }

  /// Cancels my booking on the server too (when online), then locally.
  /// Local cancel always happens so the customer is never stuck.
  /// [reason] is stored on the history entry and sent to the backend.
  /// When the booking is already done this just clears it (history
  /// keeps it as done, never as cancelled).
  Future<void> cancelBooking({String reason = ''}) async {
    final current = booking;
    if (current != null) {
      final wasDone = isDone;
      if (!wasDone && api.isOnline && current.id.isNotEmpty) {
        try {
          await api.cancelBooking(
            current.id,
            current.customerPhone,
            reason: reason,
            proofCode: proofCodeFor(current),
          );
        } catch (_) {
          // Server unreachable: still cancel on this device.
        }
      }
      final finalStatus = wasDone ? 'done' : 'cancelled';
      for (var i = 0; i < todayBookings.length; i++) {
        final b = todayBookings[i];
        final same = current.id.isNotEmpty
            ? b.id == current.id
            : b.salonId == current.salonId && b.token == current.token;
        if (same && (b.status == 'waiting' || b.status == 'serving')) {
          todayBookings[i] = b.copyWith(
            status: finalStatus,
            cancelReason: wasDone ? b.cancelReason : reason.trim(),
          );
        }
      }
      _upsertHistory(
        current.copyWith(
          status: finalStatus,
          cancelReason: wasDone ? current.cancelReason : reason.trim(),
        ),
      );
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
          (b.status == 'waiting' || b.status == 'serving')) {
        todayBookings[i] = b.copyWith(status: status);
        // My own booking just finished/skipped in demo mode: history
        // should say so even before I clear the token screen.
        final mine = booking;
        if (mine != null &&
            mine.salonId == b.salonId &&
            mine.token == b.token &&
            normalizeIndianPhone(mine.customerPhone).isNotEmpty &&
            normalizeIndianPhone(mine.customerPhone) ==
                normalizeIndianPhone(b.customerPhone)) {
          _upsertHistory(b.copyWith(status: status));
        }
      }
    }
  }

  /// Advances one barber's queue when [barber] has its own queue,
  /// otherwise the salon-level queue. Returns false when empty.
  bool _advance(Salon salon, String status, String barber) {
    if (!salon.isOpen) return false;
    final queue = barber.isEmpty ? null : salon.queueForBarber(barber);
    if (queue != null) {
      if (queue.nowServing == 0 && queue.waiting == 0) return false;
      if (queue.nowServing == 0) {
        // Nobody serving yet: NEXT starts the first waiting customer
        // instead of finishing one. nextToken is that head token on
        // backend data; demo data keeps lastToken + 1 there, so fall
        // back to the salon number when it looks like that.
        queue.nowServing =
            (queue.nextToken > 0 && queue.nextToken <= salon.lastToken)
            ? queue.nextToken
            : salon.currentNumber;
        if (queue.waiting > 0) queue.waiting -= 1;
        _checkTurnNotification();
        notifyListeners();
        return true;
      }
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
          (b.status == 'waiting' || b.status == 'serving')) {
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
        lastActionError = null;
        _checkTurnNotification();
        notifyListeners();
        return;
      } on ApiException catch (e) {
        if (e.isServerReply) {
          // Refused by the server (not owner, unknown barber...):
          // do not also advance the local queue, or this phone and
          // the server disagree about who is serving.
          lastActionError = e.message;
          notifyListeners();
          return;
        }
        // Server unreachable: fall through to the local action below.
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
    // [open] is the owner's manual switch. Effective isOpen also
    // depends on holiday/weekly hours, which only the backend knows
    // for sure — the next refresh corrects it. Closing must not wipe
    // today's token numbers online: the server keeps them, and the
    // owner panel would show an empty queue until the next poll.
    salon.manualIsOpen = open;
    salon.isOpen = open && !salon.isHolidayToday;
    if (!open && !api.isOnline) {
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
        (b.status == 'waiting' || b.status == 'serving') &&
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
    // My total service time is the best per-person estimate we have.
    if (current.estMinutes > 0) {
      return (peopleAhead() + 1) * current.estMinutes;
    }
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
  void giveRating(int stars, {String text = '', String name = '', int barberStars = 0}) {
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
    if (trimmed.isNotEmpty || barberStars > 0) {
      _reviews.putIfAbsent(salon.id, () => []).add(
        Review(
          id: 'local-${DateTime.now().microsecondsSinceEpoch}',
          name: displayName,
          stars: stars,
          text: trimmed,
          barber: current.barber,
          barberStars: barberStars,
        ),
      );
    }
    // Only a server booking can be reviewed online (the backend
    // verifies booking_id + phone). A local fallback booking has no
    // numeric id; posting it always failed silently.
    if (api.isOnline && int.tryParse(current.id) != null) {
      unawaited(
        api
            .postReview(
              salon.id,
              stars: stars,
              text: trimmed,
              bookingId: current.id,
              phone: current.customerPhone,
              barberStars: barberStars,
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
    int barberStars = 0,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || stars < 1 || stars > 5) return false;
    if (!canReview(salon)) return false;
    giveRating(stars, text: trimmed, name: name, barberStars: barberStars);
    return true;
  }

  /// Owner replies under a review. Online: POST reviews/{id}/reply.
  /// Demo: the reply is kept on this device. Returns an error message,
  /// or null on success.
  Future<String?> replyToReview(
    Salon salon,
    Review review,
    String reply,
  ) async {
    final trimmed = reply.trim();
    if (trimmed.isEmpty) {
      return hindi ? 'जवाब लिखो।' : 'Please write a reply.';
    }
    if (api.isOnline && !review.id.startsWith('local-')) {
      if (review.id.isEmpty) {
        return hindi
            ? 'इस रिव्यू का server id नहीं है, जवाब नहीं जा सकता।'
            : 'This review has no server id, reply cannot be sent.';
      }
      try {
        await api.replyToReview(salon.id, review.id, trimmed);
      } catch (_) {
        return hindi
            ? 'जवाब नहीं गया। Internet देखकर फिर कोशिश करो।'
            : 'Reply did not go. Check internet and try again.';
      }
    }
    final list = _reviews.putIfAbsent(salon.id, () => []);
    final index = list.indexWhere(
      (r) => r.id.isNotEmpty && r.id == review.id,
    );
    if (index >= 0) {
      list[index] = list[index].copyWith(ownerReply: trimmed);
    } else {
      list.add(review.copyWith(ownerReply: trimmed));
    }
    notifyListeners();
    return null;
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
      if (b.totalPrice > 0) {
        earnings += b.totalPrice;
        continue;
      }
      final names = b.services.isNotEmpty ? b.services : [b.serviceName];
      for (final service in salon.services) {
        if (names.contains(service.name)) earnings += service.price;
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

  /// Same slug rule as the backend: lowercase, non-alphanumeric runs
  /// become single dashes, no leading/trailing dash.
  static String _slugify(String value) => value
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');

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
    if (password.length < 6) {
      return hindi
          ? 'पासवर्ड कम से कम 6 अक्षर का रखो।'
          : 'Password must be at least 6 characters.';
    }
    if (_slugify(username).isEmpty) {
      return hindi
          ? 'यूज़रनेम में अक्षर या अंक रखो।'
          : 'Username must have letters or digits.';
    }
    lastRecoveryCode = '';
    if (api.isOnline) {
      try {
        final result = await api.registerSalon({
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
        lastRecoveryCode = result.recoveryCode;
        final created = result.salon;
        // Backend slugifies the username into the salon id; that id
        // (not the raw typing) is the login username.
        lastRegisteredSalonId = created?.id ?? _slugify(username);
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
    final id = _slugify(username);
    lastRegisteredSalonId = id;
    if (salons.any((s) => s.id == id)) {
      return hindi
          ? 'ये यूज़रनेम पहले से लिया हुआ है।'
          : 'That username is already taken.';
    }
    // Demo account: remember the chosen password + a one-time recovery
    // code on this device so login / forgot-password work offline too.
    lastRecoveryCode = _newRecoveryCode();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('demo_pw_$id', password);
      await prefs.setString('demo_rc_$id', lastRecoveryCode);
    } catch (_) {
      // Demo login then falls back to the sample password.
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
        lastActionError = null;
        _syncPolling();
        notifyListeners();
        return true;
      } on ApiException catch (e) {
        // 429 rate-limit reads differently from a wrong password;
        // the login screen shows this when present.
        lastActionError = e.statusCode == 429
            ? (hindi
                  ? 'बहुत बार ग़लत कोशिश हुई। कुछ मिनट बाद फिर कोशिश करो।'
                  : 'Too many failed tries. Wait a few minutes and try again.')
            : null;
        return false;
      } catch (_) {
        return false;
      }
    }
    final exists = salons.any((s) => s.id == name);
    var demoPassword = 'demo1234';
    try {
      final prefs = await SharedPreferences.getInstance();
      demoPassword = prefs.getString('demo_pw_$name') ?? demoPassword;
    } catch (_) {
      // Keep the sample password.
    }
    if (exists && password == demoPassword) {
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

  String _newRecoveryCode() {
    final random = Random.secure();
    const chars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    String part() =>
        List.generate(4, (_) => chars[random.nextInt(chars.length)]).join();
    return '${part()}-${part()}-${part()}';
  }

  /// Owner changes password while logged in. Returns an error message,
  /// or null on success. Demo: the new password is remembered on this
  /// device and the sample password stops working for that salon.
  Future<String?> changeOwnerPassword(
    String currentPassword,
    String newPassword,
  ) async {
    if (newPassword.length < 6) {
      return hindi
          ? 'नया पासवर्ड कम से कम 6 अक्षर का रखो।'
          : 'New password must be at least 6 characters.';
    }
    if (api.isOnline) {
      try {
        await api.changePassword(
          salonId: ownerSalonId ?? '',
          currentPassword: currentPassword,
          newPassword: newPassword,
        );
        return null;
      } catch (_) {
        return hindi
            ? 'पासवर्ड नहीं बदला। मौजूदा पासवर्ड देखकर फिर कोशिश करो।'
            : 'Password not changed. Check the current password and try again.';
      }
    }
    final id = ownerSalonId;
    if (id == null) {
      return hindi ? 'पहले लॉगिन करो।' : 'Please log in first.';
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('demo_pw_$id') ?? 'demo1234';
      if (currentPassword != saved) {
        return hindi
            ? 'मौजूदा पासवर्ड ग़लत है।'
            : 'Current password is wrong.';
      }
      await prefs.setString('demo_pw_$id', newPassword);
      return null;
    } catch (_) {
      return hindi
          ? 'पासवर्ड इस फ़ोन पर save नहीं हुआ।'
          : 'Password could not be saved on this phone.';
    }
  }

  /// Mints a fresh recovery code for the logged-in owner. Returns the
  /// code and an error message; exactly one is non-empty. The code is
  /// shown once by the UI and not stored (demo keeps only its copy in
  /// device storage so reset can check it offline).
  Future<(String, String?)> generateRecoveryCode() async {
    if (api.isOnline) {
      try {
        return (await api.createRecoveryCode(ownerSalonId ?? ''), null);
      } catch (_) {
        return (
          '',
          hindi
              ? 'Recovery code नहीं बना। Internet देखकर फिर कोशिश करो।'
              : 'Recovery code was not created. Check internet and try again.',
        );
      }
    }
    final id = ownerSalonId;
    if (id == null) {
      return ('', hindi ? 'पहले लॉगिन करो।' : 'Please log in first.');
    }
    final code = _newRecoveryCode();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('demo_rc_$id', code);
    } catch (_) {
      return (
        '',
        hindi
            ? 'Recovery code इस फ़ोन पर save नहीं हुआ।'
            : 'Recovery code could not be saved on this phone.',
      );
    }
    return (code, null);
  }

  /// Forgot password (login screen): username + recovery code + new
  /// password. Returns an error message, or null on success. A used
  /// demo recovery code is deleted so it cannot be reused.
  Future<String?> resetOwnerPassword({
    required String username,
    required String recoveryCode,
    required String newPassword,
  }) async {
    final name = username.trim();
    if (name.isEmpty || recoveryCode.trim().isEmpty) {
      return hindi
          ? 'यूज़रनेम और recovery code लिखो।'
          : 'Please enter username and recovery code.';
    }
    if (newPassword.length < 6) {
      return hindi
          ? 'नया पासवर्ड कम से कम 6 अक्षर का रखो।'
          : 'New password must be at least 6 characters.';
    }
    if (api.isOnline) {
      try {
        await api.resetPassword(
          username: name,
          recoveryCode: recoveryCode.trim(),
          newPassword: newPassword,
        );
        return null;
      } catch (_) {
        return hindi
            ? 'पासवर्ड reset नहीं हुआ। यूज़रनेम और recovery code देखो।'
            : 'Password was not reset. Check username and recovery code.';
      }
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('demo_rc_$name') ?? '';
      if (saved.isEmpty ||
          saved.toUpperCase() != recoveryCode.trim().toUpperCase()) {
        return hindi
            ? 'Recovery code ग़लत है।'
            : 'Recovery code is wrong.';
      }
      await prefs.setString('demo_pw_$name', newPassword);
      await prefs.remove('demo_rc_$name');
      return null;
    } catch (_) {
      return hindi
          ? 'पासवर्ड reset नहीं हुआ।'
          : 'Password was not reset.';
    }
  }

  // ------------------------------------------------------ owner salon edits

  /// Pushes one salon-field update to the backend when online. Local
  /// value is already applied by the caller (same pattern as photo /
  /// place). Returns an error message when the server copy failed.
  Future<String?> _pushSalonUpdate(
    Salon salon,
    Map<String, dynamic> body,
  ) async {
    notifyListeners();
    if (!api.isOnline) return null;
    try {
      await api.updateSalon(salon.id, body);
      return null;
    } catch (_) {
      return hindi
          ? 'इस फ़ोन पर बदल गया, server पर नहीं गया। Internet देखकर फिर सेव करो।'
          : 'Changed on this phone but not saved to the server. Check internet and save again.';
    }
  }

  Future<String?> setQueuePaused(Salon salon, bool paused) {
    salon.queuePaused = paused;
    return _pushSalonUpdate(salon, {'queue_paused': paused});
  }

  /// Replaces the barber list (add / remove / rename all go through
  /// here). Per-barber queues follow: new barbers get a fresh queue,
  /// removed barbers lose theirs, today's bookings keep the old name
  /// unless [renamedFrom]/[renamedTo] say it was a rename.
  Future<String?> saveBarbers(
    Salon salon,
    List<String> barbers, {
    String renamedFrom = '',
    String renamedTo = '',
  }) async {
    if (barbers.length > 50) {
      return hindi
          ? 'ज़्यादा से ज़्यादा 50 बार्बर रख सकते हो।'
          : 'At most 50 barbers.';
    }
    salon.barbers = List.of(barbers);
    final queues = <BarberQueue>[];
    for (final barber in barbers) {
      final oldName =
          (barber == renamedTo && renamedFrom.isNotEmpty)
              ? renamedFrom
              : barber;
      final existing = salon.queueForBarber(oldName);
      queues.add(
        existing == null
            ? BarberQueue(
                barber: barber,
                nowServing: salon.currentNumber,
                waiting: 0,
                nextToken: salon.lastToken + 1,
              )
            : BarberQueue(
                barber: barber,
                nowServing: existing.nowServing,
                waiting: existing.waiting,
                nextToken: existing.nextToken,
              ),
      );
    }
    salon.barberQueues = queues;
    if (renamedFrom.isNotEmpty && renamedTo.isNotEmpty) {
      for (var i = 0; i < todayBookings.length; i++) {
        final b = todayBookings[i];
        if (b.salonId == salon.id && b.barber == renamedFrom) {
          todayBookings[i] = b.copyWith(barber: renamedTo);
        }
      }
    }
    return _pushSalonUpdate(salon, {'barbers': salon.barbers});
  }

  Future<String?> saveServices(Salon salon, List<SalonService> services) async {
    // Server rules: 1-50 services, price >= 0, duration 5-480 min.
    // Checking here keeps a rejected save from changing only the
    // local copy.
    if (services.isEmpty || services.length > 50) {
      return hindi
          ? '1 से 50 सर्विस रखो।'
          : 'Keep between 1 and 50 services.';
    }
    for (final service in services) {
      if (service.price < 0 ||
          service.minutes < 5 ||
          service.minutes > 480) {
        return hindi
            ? 'कीमत 0 या ज़्यादा और समय 5 से 480 मिनट रखो।'
            : 'Price must be 0 or more and duration 5 to 480 minutes.';
      }
    }
    salon.services = List.of(services);
    return _pushSalonUpdate(salon, {
      'services': salon.services.map((s) => s.toJson()).toList(),
    });
  }

  Future<String?> saveOffer(Salon salon, SalonOffer? offer) {
    salon.offer = offer;
    return _pushSalonUpdate(salon, {'offer': offer?.toJson()});
  }

  Future<String?> saveWeeklyHours(
    Salon salon,
    Map<String, DayHours> hours,
  ) async {
    // Validate before applying. Overnight is allowed (6:00 PM to
    // 2:00 AM = closes next day); only unparseable text or
    // close == open (would mean 24 hours) is rejected here.
    for (final entry in hours.entries) {
      if (entry.value.closed) continue;
      final open = timeToMinutes(entry.value.open);
      final close = timeToMinutes(entry.value.close);
      if (open == null || close == null || close == open) {
        return hindi
            ? 'समय सही लिखो, जैसे 9:00 AM से 9:00 PM। रात वाला सैलून 6:00 PM से 2:00 AM भी लिख सकता है (अगले दिन बंद)।'
            : 'Write times like 9:00 AM to 9:00 PM. A night salon can write 6:00 PM to 2:00 AM (closes next day).';
      }
    }
    salon.weeklyHours = Map.of(hours);
    return _pushSalonUpdate(salon, {
      'weekly_hours': hours.map((k, v) => MapEntry(k, v.toJson())),
    });
  }

  Future<String?> saveHolidays(Salon salon, List<String> holidays) async {
    if (holidays.length > 30) {
      return hindi
          ? 'ज़्यादा से ज़्यादा 30 छुट्टी रख सकते हो।'
          : 'At most 30 holidays.';
    }
    salon.holidays = List.of(holidays);
    return _pushSalonUpdate(salon, {'holidays': salon.holidays});
  }

  Future<String?> saveGallery(Salon salon, List<String> gallery) async {
    if (gallery.length > 5) {
      return hindi
          ? 'Gallery में ज़्यादा से ज़्यादा 5 फ़ोटो रख सकते हो।'
          : 'At most 5 gallery photos.';
    }
    salon.gallery = List.of(gallery);
    return _pushSalonUpdate(salon, {'gallery': salon.gallery});
  }

  Future<String?> saveAmenitiesLanguages(
    Salon salon, {
    required List<String> amenities,
    required List<String> languages,
  }) async {
    if (amenities.length > 12 || languages.length > 6) {
      return hindi
          ? 'ज़्यादा से ज़्यादा 12 सुविधाएँ और 6 भाषाएँ रख सकते हो।'
          : 'At most 12 amenities and 6 languages.';
    }
    salon.amenities = List.of(amenities);
    salon.languages = List.of(languages);
    return _pushSalonUpdate(salon, {
      'amenities': salon.amenities,
      'languages': salon.languages,
    });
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
    // Server PUT requires a non-empty area; sending '' was a 400
    // that left the local copy changed and the server copy stale.
    if (area.trim().isEmpty) {
      return hindi ? 'इलाका लिखो।' : 'Please enter the area.';
    }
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
            ? 'शहर/इलाका इस फ़ोन पर बदल गया, server पर नहीं गया। Internet देखकर फिर सेव करो।'
            : 'City/area changed on this phone but not saved to the server. Check internet and save again.';
      }
    }
    return null;
  }

  /// Owner sets the salon WhatsApp number customers message on.
  /// Empty clears it (customer button falls back to the phone).
  /// Returns an error message, or null on success.
  Future<String?> updateSalonWhatsapp(Salon salon, String value) async {
    final trimmed = value.trim();
    if (trimmed.isNotEmpty && validateCustomerPhone(trimmed) != null) {
      return hindi
          ? 'सही 10 अंकों का WhatsApp नंबर लिखो, या खाली छोड़ो।'
          : 'Enter a valid 10-digit WhatsApp number, or leave it empty.';
    }
    salon.whatsapp = trimmed;
    notifyListeners();
    if (api.isOnline) {
      try {
        await api.updateSalon(salon.id, {'whatsapp': trimmed});
      } catch (_) {
        return hindi
            ? 'WhatsApp नंबर इस फ़ोन पर बदल गया, server पर नहीं गया। Internet देखकर फिर सेव करो।'
            : 'WhatsApp number changed on this phone but not saved to the server. Check internet and save again.';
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
      if (isHttp && (value.length > 500 || value.contains(' '))) {
        return hindi
            ? 'फ़ोटो का link बहुत लंबा है या उसमें space है।'
            : 'Photo link is too long or contains spaces.';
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
            ? 'फ़ोटो इस फ़ोन पर लग गई, server पर नहीं गई। Internet देखकर फिर सेव करो।'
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
