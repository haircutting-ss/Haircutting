import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

/// Thrown when a backend call fails (network error, non-2xx status, bad
/// data). Callers fall back to the local demo store.
class ApiException implements Exception {
  ApiException(this.message);

  final String message;

  @override
  String toString() => 'ApiException: $message';
}

/// Owner session returned by POST /api/auth/login.
class OwnerSession {
  const OwnerSession({required this.token, required this.salonId});

  final String token;
  final String salonId;
}

/// Thin client for the Haircutting backend (FastAPI).
///
/// When [baseUrl] is empty the app runs in offline demo mode and this client
/// is never used — the local demo store is the source of truth instead.
/// Pass the URL with --dart-define API_BASE_URL=http://localhost:8000
class ApiClient {
  ApiClient({String baseUrl = ''})
    : baseUrl = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

  /// Base URL of the backend, '' means offline demo mode.
  final String baseUrl;

  /// Owner token from login, sent on owner-only endpoints.
  String? ownerToken;

  bool get isOnline => baseUrl.isNotEmpty;

  Map<String, String> get _headers {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (ownerToken != null && ownerToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $ownerToken';
    }
    return headers;
  }

  Future<dynamic> _get(String path) async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl$path'), headers: _headers)
          .timeout(const Duration(seconds: 10));
      return _decode(response);
    } on ApiException {
      rethrow; // _decode already made a clear message; do not re-wrap it.
    } catch (e) {
      throw ApiException('Could not reach the server: $e');
    }
  }

  Future<dynamic> _post(String path, Map<String, dynamic> body) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl$path'),
            headers: _headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 10));
      return _decode(response);
    } on ApiException {
      rethrow; // _decode already made a clear message; do not re-wrap it.
    } catch (e) {
      throw ApiException('Could not reach the server: $e');
    }
  }

  Future<dynamic> _put(String path, Map<String, dynamic> body) async {
    try {
      final response = await http
          .put(
            Uri.parse('$baseUrl$path'),
            headers: _headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 10));
      return _decode(response);
    } on ApiException {
      rethrow; // _decode already made a clear message; do not re-wrap it.
    } catch (e) {
      throw ApiException('Could not reach the server: $e');
    }
  }

  /// Response-shape guards: a bare `data as List` cast throws a TypeError
  /// (not ApiException) when the server sends an error object with 200.
  Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map) {
      return data.map((k, v) => MapEntry(k.toString(), v));
    }
    throw ApiException('Unexpected server reply (expected an object).');
  }

  List<Map<String, dynamic>> _asMapList(dynamic data) {
    if (data is List) {
      return data
          .whereType<Map>()
          .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
          .toList();
    }
    throw ApiException('Unexpected server reply (expected a list).');
  }

  dynamic _decode(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        'Server returned ${response.statusCode}: ${response.body}',
      );
    }
    if (response.body.isEmpty) return null;
    return jsonDecode(response.body);
  }

  Future<bool> checkHealth() async {
    try {
      await _get('/api/health');
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<List<Salon>> fetchSalons() async {
    final data = await _get('/api/salons');
    return _asMapList(data).map(Salon.fromJson).toList();
  }

  Future<Salon> fetchSalon(String id) async {
    final data = await _get('/api/salons/${Uri.encodeComponent(id)}');
    return Salon.fromJson(_asMap(data));
  }

  Future<Booking> createBooking({
    required String salonId,
    required String serviceName,
    required String barber,
    required String customerName,
    required String customerPhone,
    String timeSlot = '',
  }) async {
    // Token-based booking: no time slot is sent unless an old caller
    // still passes one.
    final data = await _post('/api/bookings', {
      'salon_id': salonId,
      'service_name': serviceName,
      'barber': barber,
      'customer_name': customerName,
      'customer_phone': customerPhone,
      if (timeSlot.isNotEmpty) 'time_slot': timeSlot,
    });
    return Booking.fromJson(_asMap(data));
  }

  Future<Booking> fetchBooking(String id) async {
    final data = await _get('/api/bookings/${Uri.encodeComponent(id)}');
    return Booking.fromJson(_asMap(data));
  }

  /// Cancels a booking. Phone proves it is the customer's own booking.
  Future<void> cancelBooking(String id, String phone) async {
    await _post('/api/bookings/${Uri.encodeComponent(id)}/cancel', {
      'phone': phone,
    });
  }

  /// Owner-only: today's bookings for one salon.
  Future<List<Booking>> fetchSalonBookings(String salonId) async {
    final data = await _get(
      '/api/salons/${Uri.encodeComponent(salonId)}/bookings',
    );
    return _asMapList(data).map(Booking.fromJson).toList();
  }

  /// Owner-only queue action: 'next', 'skip' or 'no-show'. [barber] is
  /// sent when the owner picked a barber in the panel.
  Future<void> queueAction(
    String salonId,
    String action, {
    String barber = '',
  }) async {
    await _post('/api/salons/${Uri.encodeComponent(salonId)}/$action', {
      if (barber.isNotEmpty) 'barber': barber,
    });
  }

  /// Owner-only: today's report (totals, earnings estimate, busy hour).
  Future<SalonReport> fetchReport(String salonId) async {
    final data = await _get(
      '/api/salons/${Uri.encodeComponent(salonId)}/report',
    );
    return SalonReport.fromJson(_asMap(data));
  }

  /// Registers a new salon. Returns the created salon when the server
  /// sends one back, otherwise null.
  Future<Salon?> registerSalon(Map<String, dynamic> body) async {
    final data = await _post('/api/salons/register', body);
    if (data is Map && (data['id'] ?? '').toString().isNotEmpty) {
      return Salon.fromJson(_asMap(data));
    }
    return null;
  }

  Future<List<Review>> fetchReviews(String salonId) async {
    final data = await _get(
      '/api/salons/${Uri.encodeComponent(salonId)}/reviews',
    );
    return _asMapList(data).map(Review.fromJson).toList();
  }

  /// Review for a finished booking only: [bookingId] + [phone] prove it.
  Future<Review> postReview(
    String salonId, {
    required int stars,
    required String text,
    required String name,
    String bookingId = '',
    String phone = '',
  }) async {
    final data = await _post(
      '/api/salons/${Uri.encodeComponent(salonId)}/reviews',
      {
        'booking_id': bookingId,
        'phone': phone,
        'stars': stars,
        'text': text,
        'name': name,
      },
    );
    return Review.fromJson(_asMap(data));
  }

  Future<OwnerSession> login(String username, String password) async {
    final data = await _post('/api/auth/login', {
      'username': username,
      'password': password,
    });
    final map = _asMap(data);
    final session = OwnerSession(
      token: map['token']?.toString() ?? '',
      salonId: map['salon_id']?.toString() ?? '',
    );
    if (session.token.isEmpty || session.salonId.isEmpty) {
      throw ApiException('Login failed: unexpected server reply.');
    }
    ownerToken = session.token;
    return session;
  }

  /// Owner-only: update salon details, e.g. {'is_open': true}.
  Future<void> updateSalon(String salonId, Map<String, dynamic> body) async {
    await _put('/api/salons/${Uri.encodeComponent(salonId)}', body);
  }
}
