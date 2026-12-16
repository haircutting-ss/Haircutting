import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

/// Thrown when a backend call fails (network error, non-2xx status, bad
/// data). Callers fall back to the local demo store.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;

  /// HTTP status when the server answered, null when it could not be
  /// reached at all. Callers fall back to the local demo store only
  /// for the null case — a server rejection (409 duplicate booking,
  /// 403 wrong owner...) must never silently become a fake local
  /// token/action.
  final int? statusCode;

  bool get isServerReply => statusCode != null;

  @override
  String toString() => 'ApiException: $message';
}

/// Result of POST /api/salons/register. [recoveryCode] is shown to the
/// owner exactly once (the backend returns it only here); '' when an
/// older backend does not send one.
class RegisterResult {
  const RegisterResult({this.salon, this.recoveryCode = '', this.token = ''});

  final Salon? salon;
  final String recoveryCode;

  /// Owner token the backend returns with the registration. The app
  /// still asks the owner to log in once (so the one-time recovery
  /// code dialog is not swapped away by an auto-login), so this is
  /// carried for completeness, not stored.
  final String token;
}

/// Owner session returned by POST /api/auth/login.
class OwnerSession {
  const OwnerSession({required this.token, required this.salonId});

  final String token;
  final String salonId;
}

/// Customer account session returned by POST /api/accounts/register
/// and /api/accounts/login: {token, account:{id,name,phone}}.
class AccountSession {
  const AccountSession({required this.token, required this.account});

  final String token;
  final CustomerAccount account;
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

  /// Customer account token, sent on account endpoints and attached
  /// to bookings / salon registration so they link to the account.
  /// Kept separate from [ownerToken]: the backend rejects an account
  /// token on owner endpoints and vice versa.
  String? accountToken;

  bool get isOnline => baseUrl.isNotEmpty;

  /// Default bearer: the account token when logged in (bookings and
  /// salon registration link to the account), else the owner token.
  /// Owner-only calls pass [_ownerBearer] explicitly.
  String? get _defaultBearer =>
      (accountToken != null && accountToken!.isNotEmpty)
      ? accountToken
      : ownerToken;

  String? get _ownerBearer =>
      (ownerToken != null && ownerToken!.isNotEmpty)
      ? ownerToken
      : accountToken;

  Map<String, String> _headersFor(String? bearer) {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (bearer != null && bearer.isNotEmpty) {
      headers['Authorization'] = 'Bearer $bearer';
    }
    return headers;
  }

  Future<dynamic> _get(
    String path, {
    Map<String, String> extraHeaders = const {},
    String? bearer,
    bool useDefaultBearer = true,
  }) async {
    try {
      final response = await http
          .get(
            Uri.parse('$baseUrl$path'),
            headers: {
              ..._headersFor(bearer ?? (useDefaultBearer ? _defaultBearer : null)),
              ...extraHeaders,
            },
          )
          .timeout(const Duration(seconds: 10));
      return _decode(response);
    } on ApiException {
      rethrow; // _decode already made a clear message; do not re-wrap it.
    } catch (e) {
      throw ApiException('Could not reach the server: $e');
    }
  }

  Future<dynamic> _post(
    String path,
    Map<String, dynamic> body, {
    String? bearer,
    bool useDefaultBearer = true,
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl$path'),
            headers: _headersFor(
              bearer ?? (useDefaultBearer ? _defaultBearer : null),
            ),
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

  Future<dynamic> _put(
    String path,
    Map<String, dynamic> body, {
    String? bearer,
    bool useDefaultBearer = true,
  }) async {
    try {
      final response = await http
          .put(
            Uri.parse('$baseUrl$path'),
            headers: _headersFor(
              bearer ?? (useDefaultBearer ? _defaultBearer : null),
            ),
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
      // FastAPI errors arrive as {"detail": "..."}; show that text,
      // not the raw JSON body.
      var detail = response.body;
      try {
        final parsed = jsonDecode(response.body);
        if (parsed is Map && parsed['detail'] != null) {
          detail = parsed['detail'].toString();
        }
      } catch (_) {
        // Non-JSON error body: keep it as-is.
      }
      throw ApiException(detail, statusCode: response.statusCode);
    }
    if (response.body.isEmpty) return null;
    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw ApiException(
        'Unexpected server reply (not JSON).',
        statusCode: response.statusCode,
      );
    }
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
    List<String> services = const [],
    String note = '',
    String styleLink = '',
  }) async {
    // Token-based booking: no time slot is sent unless an old caller
    // still passes one. service_name (joined) goes along with the
    // services list so an older backend still understands the booking.
    final data = await _post('/api/bookings', {
      'salon_id': salonId,
      'service_name': serviceName,
      'services': services.isNotEmpty ? services : [serviceName],
      'barber': barber,
      'customer_name': customerName,
      'customer_phone': customerPhone,
      if (timeSlot.isNotEmpty) 'time_slot': timeSlot,
      if (note.trim().isNotEmpty) 'note': note.trim(),
      if (styleLink.trim().isNotEmpty) 'style_link': styleLink.trim(),
      // total_price / est_minutes are NOT sent: the backend computes
      // them from the salon's own service list + offer and ignores
      // client-sent values.
    });
    return Booking.fromJson(_asMap(data));
  }

  /// Past bookings for a phone number (customer history). Privacy:
  /// the proof code from a booking made on this device goes along
  /// (query + header) so a backend that requires proof of ownership
  /// accepts it; an older backend simply ignores the extra values.
  /// A 401/403 surfaces as ApiException with that statusCode — the
  /// caller asks the customer for the code instead of crashing.
  Future<List<Booking>> fetchBookingHistory(
    String phone, {
    String proofCode = '',
  }) async {
    final code = proofCode.trim();
    final data = await _get(
      '/api/bookings/history?phone=${Uri.encodeQueryComponent(phone)}'
      '${code.isEmpty ? '' : '&proof_code=${Uri.encodeQueryComponent(code)}'}',
      extraHeaders: code.isEmpty ? const {} : {'X-Proof-Code': code},
    );
    return _asMapList(data).map(Booking.fromJson).toList();
  }

  /// Customer reports a salon (fake listing, wrong price, behaviour...).
  Future<void> reportSalon(
    String salonId, {
    required String reason,
    String details = '',
    String phone = '',
  }) async {
    // The backend report route stores only reason + phone (max 500
    // chars); a separate 'details' field was silently dropped, so
    // the details are folded into the reason text.
    var fullReason = reason.trim();
    if (details.trim().isNotEmpty) {
      fullReason = '$fullReason — ${details.trim()}';
    }
    if (fullReason.length > 500) {
      fullReason = fullReason.substring(0, 500);
    }
    await _post('/api/salons/${Uri.encodeComponent(salonId)}/report', {
      'reason': fullReason,
      if (phone.trim().isNotEmpty) 'phone': phone.trim(),
    });
  }

  /// Owner-only: add a walk-in customer standing at the shop.
  Future<Booking> addWalkIn(
    String salonId, {
    required String customerName,
    String customerPhone = '',
    required List<String> services,
    String barber = '',
    String note = '',
  }) async {
    final data = await _post(
      '/api/salons/${Uri.encodeComponent(salonId)}/walk-in',
      {
        'customer_name': customerName,
        if (customerPhone.trim().isNotEmpty)
          'customer_phone': customerPhone.trim(),
        'service_name': services.join(' + '),
        'services': services,
        'barber': barber,
        if (note.trim().isNotEmpty) 'note': note.trim(),
        // Price/time computed by the backend, as in createBooking.
      },
      bearer: _ownerBearer,
    );
    return Booking.fromJson(_asMap(data));
  }

  /// Owner-only: reply under a customer review.
  Future<void> replyToReview(String salonId, String reviewId, String reply) async {
    await _put(
      '/api/salons/${Uri.encodeComponent(salonId)}/reviews/${Uri.encodeComponent(reviewId)}/reply',
      {'reply': reply},
      bearer: _ownerBearer,
    );
  }

  /// One booking's live status. Phone + proof code prove ownership
  /// when the backend asks for them; both are optional so an older
  /// backend (id-only) keeps working.
  Future<Booking> fetchBooking(
    String id, {
    String phone = '',
    String proofCode = '',
  }) async {
    final code = proofCode.trim();
    final query = <String>[
      if (phone.trim().isNotEmpty)
        'phone=${Uri.encodeQueryComponent(phone.trim())}',
      if (code.isNotEmpty) 'proof_code=${Uri.encodeQueryComponent(code)}',
    ].join('&');
    final data = await _get(
      '/api/bookings/${Uri.encodeComponent(id)}'
      '${query.isEmpty ? '' : '?$query'}',
      extraHeaders: code.isEmpty ? const {} : {'X-Proof-Code': code},
    );
    return Booking.fromJson(_asMap(data));
  }

  /// Cancels a booking. Phone proves it is the customer's own booking.
  /// [reason] is the customer's chosen cancellation reason, when given.
  Future<void> cancelBooking(
    String id,
    String phone, {
    String reason = '',
    String proofCode = '',
  }) async {
    await _post('/api/bookings/${Uri.encodeComponent(id)}/cancel', {
      'phone': phone,
      if (proofCode.trim().isNotEmpty) 'proof_code': proofCode.trim(),
      if (reason.trim().isNotEmpty) 'cancel_reason': reason.trim(),
      if (reason.trim().isNotEmpty) 'reason': reason.trim(),
    });
  }

  /// Owner-only: today's bookings for one salon.
  Future<List<Booking>> fetchSalonBookings(String salonId) async {
    final data = await _get(
      '/api/salons/${Uri.encodeComponent(salonId)}/bookings',
      bearer: _ownerBearer,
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
    if (!const {'next', 'skip', 'no-show'}.contains(action)) {
      throw ApiException('Unknown queue action: $action');
    }
    await _post(
      '/api/salons/${Uri.encodeComponent(salonId)}/$action',
      {if (barber.isNotEmpty) 'barber': barber},
      bearer: _ownerBearer,
    );
  }

  /// Owner-only: today's report (totals, earnings estimate, busy hour).
  Future<SalonReport> fetchReport(String salonId) async {
    final data = await _get(
      '/api/salons/${Uri.encodeComponent(salonId)}/report',
      bearer: _ownerBearer,
    );
    return SalonReport.fromJson(_asMap(data));
  }

  /// Registers a new salon. The reply may be the salon itself (with a
  /// recovery_code field) or {salon: {...}, recovery_code: '...'}; both
  /// shapes are read. The recovery code comes back only this once.
  Future<RegisterResult> registerSalon(Map<String, dynamic> body) async {
    final data = await _post('/api/salons/register', body);
    if (data is! Map) return const RegisterResult();
    final map = _asMap(data);
    final recovery = (map['recovery_code'] ?? '').toString();
    final token = (map['token'] ?? '').toString();
    final nested = map['salon'];
    if (nested is Map) {
      return RegisterResult(
        salon: Salon.fromJson(_asMap(nested)),
        recoveryCode: recovery,
        token: token,
      );
    }
    if ((map['id'] ?? '').toString().isNotEmpty) {
      return RegisterResult(
        salon: Salon.fromJson(map),
        recoveryCode: recovery,
        token: token,
      );
    }
    return RegisterResult(recoveryCode: recovery, token: token);
  }

  /// Owner-only: mint a fresh recovery code (old one stops working).
  /// Returned once; the app shows it and does not store it.
  Future<String> createRecoveryCode(String salonId) async {
    final data = await _post(
      '/api/auth/recovery-code',
      {'salon_id': salonId},
      bearer: _ownerBearer,
    );
    final map = _asMap(data);
    final code = (map['recovery_code'] ?? map['code'] ?? '').toString();
    if (code.isEmpty) {
      throw ApiException('Recovery code failed: unexpected server reply.');
    }
    return code;
  }

  /// Forgot password: username + recovery code -> new password.
  Future<void> resetPassword({
    required String username,
    required String recoveryCode,
    required String newPassword,
  }) async {
    await _post(
      '/api/auth/reset-password',
      {
        'salon_id': username,
        'recovery_code': recoveryCode,
        'new_password': newPassword,
      },
      useDefaultBearer: false,
    );
  }

  /// Owner-only: change password while logged in.
  Future<void> changePassword({
    required String salonId,
    required String currentPassword,
    required String newPassword,
  }) async {
    await _post(
      '/api/auth/change-password',
      {
        'salon_id': salonId,
        'current_password': currentPassword,
        'new_password': newPassword,
      },
      bearer: _ownerBearer,
    );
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
    String bookingId = '',
    String phone = '',
    int barberStars = 0,
  }) async {
    // The backend requires booking_id as a JSON number; sending the
    // app's string id made every online review fail with 400.
    // 'name' and 'barber' are not sent: the backend takes the name
    // from the booking and stores only barber_rating.
    final bookingIdNumber = int.tryParse(bookingId);
    if (bookingIdNumber == null) {
      throw ApiException('Review needs a server booking id.');
    }
    final data = await _post(
      '/api/salons/${Uri.encodeComponent(salonId)}/reviews',
      {
        'booking_id': bookingIdNumber,
        'phone': phone,
        'stars': stars,
        'text': text,
        if (barberStars >= 1 && barberStars <= 5)
          'barber_rating': barberStars,
      },
    );
    return Review.fromJson(_asMap(data));
  }

  Future<OwnerSession> login(String username, String password) async {
    final data = await _post(
      '/api/auth/login',
      {'username': username, 'password': password},
      useDefaultBearer: false,
    );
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
    await _put(
      '/api/salons/${Uri.encodeComponent(salonId)}',
      body,
      bearer: _ownerBearer,
    );
  }

  // ------------------------------------------------------- customer account
  // Contract: POST /api/accounts/register {name,phone,password} and
  // POST /api/accounts/login {phone,password} -> {token, account};
  // GET /api/accounts/me; POST /api/accounts/logout;
  // GET/PUT /api/accounts/me/favourites {salon_ids};
  // GET /api/accounts/me/bookings; GET /api/accounts/me/salon
  // (404 when the account has no salon yet).

  AccountSession _parseAccountSession(dynamic data) {
    final map = _asMap(data);
    final nested = map['account'];
    final account = nested is Map
        ? CustomerAccount.fromJson(_asMap(nested))
        : CustomerAccount.fromJson(map);
    final token = (map['token'] ?? '').toString();
    if (token.isEmpty || account.phone.isEmpty) {
      throw ApiException('Account reply was incomplete. Try again.');
    }
    accountToken = token;
    return AccountSession(token: token, account: account);
  }

  Future<AccountSession> registerAccount({
    required String name,
    required String phone,
    required String password,
  }) async {
    final data = await _post(
      '/api/accounts/register',
      {'name': name, 'phone': phone, 'password': password},
      useDefaultBearer: false,
    );
    return _parseAccountSession(data);
  }

  Future<AccountSession> loginAccount({
    required String phone,
    required String password,
  }) async {
    final data = await _post(
      '/api/accounts/login',
      {'phone': phone, 'password': password},
      useDefaultBearer: false,
    );
    return _parseAccountSession(data);
  }

  Future<CustomerAccount> fetchAccountMe() async {
    final data = await _get('/api/accounts/me', bearer: accountToken);
    final map = _asMap(data);
    final nested = map['account'];
    return nested is Map
        ? CustomerAccount.fromJson(_asMap(nested))
        : CustomerAccount.fromJson(map);
  }

  Future<void> logoutAccount() async {
    await _post(
      '/api/accounts/logout',
      const {},
      bearer: accountToken,
    );
  }

  Future<List<String>> fetchAccountFavourites() async {
    final data = await _get(
      '/api/accounts/me/favourites',
      bearer: accountToken,
    );
    return _parseSalonIds(data);
  }

  Future<List<String>> putAccountFavourites(List<String> salonIds) async {
    final data = await _put(
      '/api/accounts/me/favourites',
      {'salon_ids': salonIds},
      bearer: accountToken,
    );
    return _parseSalonIds(data);
  }

  List<String> _parseSalonIds(dynamic data) {
    final raw = data is Map
        ? (data['salon_ids'] ?? data['favourites'] ?? data['ids'])
        : data;
    if (raw is! List) return const [];
    return raw
        .map((value) => value.toString().trim())
        .where((value) => value.isNotEmpty)
        .toList();
  }

  Future<List<Booking>> fetchAccountBookings() async {
    final data = await _get('/api/accounts/me/bookings', bearer: accountToken);
    final raw = data is Map ? data['bookings'] : data;
    return _asMapList(raw).map(Booking.fromJson).toList();
  }

  /// The account's own salon, or null when it has none (404).
  Future<Salon?> fetchAccountSalon() async {
    try {
      final data = await _get('/api/accounts/me/salon', bearer: accountToken);
      if (data == null) return null;
      final map = _asMap(data);
      final nested = map['salon'];
      if (nested is Map) return Salon.fromJson(_asMap(nested));
      if ((map['id'] ?? '').toString().isEmpty) return null;
      return Salon.fromJson(map);
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }
}
