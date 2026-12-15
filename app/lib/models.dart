/// Tolerant JSON readers: the backend (or an old saved booking) may send
/// a number where a string is expected, "1" for a bool, etc. A hard
/// `as String?` cast throws on that and takes the whole list down, so
/// every fromJson below goes through these instead.
String _jsonString(Object? value, [String fallback = '']) =>
    value == null ? fallback : value.toString();

int _jsonInt(Object? value, [int fallback = 0]) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

double _jsonDouble(Object? value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

double? _jsonDoubleOrNull(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '');
}

bool _jsonBool(Object? value, [bool fallback = false]) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    if (value.toLowerCase() == 'true' || value == '1') return true;
    if (value.toLowerCase() == 'false' || value == '0') return false;
  }
  return fallback;
}

List<Map<String, dynamic>> _jsonMapList(Object? value) {
  if (value is! List) return const [];
  return value
      .whereType<Map>()
      .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
      .toList();
}

List<String> _jsonStringList(Object? value) {
  if (value is! List) return const [];
  return value.map((e) => e.toString()).toList();
}

/// Barber choice meaning "any barber — whoever is free first". Sent to
/// POST /api/bookings as-is; the backend auto-assigns the least busy
/// barber and returns the assigned name in the booking. Offline, the
/// local store picks the least busy barber itself.
const String anyBarber = 'any';

/// Legacy time-slot strings. Booking is token-based now and the form no
/// longer asks for a slot; kept only so old saved bookings still parse.
const List<String> bookingTimeSlots = [
  '10:00 AM',
  '11:00 AM',
  '12:00 PM',
  '2:00 PM',
  '4:00 PM',
  '6:00 PM',
];

/// Returns an error message when [value] is not a usable customer name,
/// otherwise null.
String? validateCustomerName(String value, {bool hindi = false}) {
  if (value.trim().isEmpty) {
    return hindi ? 'अपना नाम लिखो।' : 'Please enter your name.';
  }
  if (value.trim().length < 2) {
    return hindi ? 'पूरा नाम लिखो।' : 'Please enter your full name.';
  }
  return null;
}

/// Returns an error message when [value] is not a usable phone number,
/// otherwise null. Accepts numbers with spaces, dashes or a +91 prefix.
String? validateCustomerPhone(String value, {bool hindi = false}) {
  final digits = normalizeIndianPhone(value);
  if (digits.isEmpty) {
    return hindi ? 'अपना फ़ोन नंबर लिखो।' : 'Please enter your phone number.';
  }
  if (digits.length != 10) {
    return hindi
        ? 'सही 10 अंकों का मोबाइल नंबर लिखो।'
        : 'Please enter a valid 10-digit phone number.';
  }
  return null;
}

/// Digits only, with a leading 91 (country code) or 0 removed, so a valid
/// Indian mobile is exactly 10 digits. Returns '' for masked numbers.
String normalizeIndianPhone(String value) {
  if (value.contains('X') || value.contains('x')) return '';
  var digits = value.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.length == 12 && digits.startsWith('91')) {
    digits = digits.substring(2);
  } else if (digits.length == 11 && digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  return digits;
}

/// wa.me-ready number (country code + 10 digits), '' when not usable.
String whatsappNumber(String value) {
  final digits = normalizeIndianPhone(value);
  return digits.length == 10 ? '91$digits' : '';
}

class SalonService {
  const SalonService({
    required this.name,
    required this.price,
    required this.minutes,
  });

  final String name;
  final int price;
  final int minutes;

  factory SalonService.fromJson(Map<String, dynamic> json) {
    return SalonService(
      name: _jsonString(json['name']),
      price: _jsonInt(json['price']),
      minutes: _jsonInt(json['minutes'], 20),
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'price': price,
    'minutes': minutes,
  };
}

/// One barber's live queue, from salon.barber_queues in the API.
/// Empty list on a salon means: use the salon-level queue instead.
class BarberQueue {
  BarberQueue({
    required this.barber,
    required this.nowServing,
    required this.waiting,
    required this.nextToken,
  });

  final String barber;
  int nowServing;
  int waiting;
  int nextToken;

  factory BarberQueue.fromJson(Map<String, dynamic> json) {
    return BarberQueue(
      barber: _jsonString(json['barber']),
      nowServing: _jsonInt(json['now_serving']),
      waiting: _jsonInt(json['waiting']),
      nextToken: _jsonInt(json['next_token']),
    );
  }

  Map<String, dynamic> toJson() => {
    'barber': barber,
    'now_serving': nowServing,
    'waiting': waiting,
    'next_token': nextToken,
  };
}

/// Owner report for today, from GET /api/salons/{id}/report. Field names
/// are read tolerantly because the backend is still being built.
class SalonReport {
  const SalonReport({
    required this.total,
    required this.done,
    required this.noShow,
    required this.cancelled,
    required this.estimatedEarnings,
    required this.busiestHour,
    required this.repeatCustomers,
  });

  final int total;
  final int done;
  final int noShow;
  final int cancelled;
  final int estimatedEarnings;
  final String busiestHour;
  final int repeatCustomers;

  factory SalonReport.fromJson(Map<String, dynamic> json) {
    int pick(List<String> keys) {
      for (final key in keys) {
        final value = json[key];
        if (value is num) return value.toInt();
      }
      return 0;
    }

    final busy = json['busiest_hour'] ?? json['busy_hour'];
    return SalonReport(
      total: pick(['total', 'total_today', 'today_total', 'bookings']),
      done: pick(['done', 'completed']),
      noShow: pick(['no_show', 'no-show', 'noshow']),
      cancelled: pick(['cancelled', 'canceled']),
      estimatedEarnings: pick([
        'estimated_earnings',
        'earnings',
        'estimated_income',
        'income',
      ]),
      busiestHour: busy == null ? '—' : busy.toString(),
      repeatCustomers: pick(['repeat_customers', 'repeat', 'repeats']),
    );
  }
}

class Salon {
  Salon({
    required this.id,
    required this.name,
    required this.area,
    this.city = '',
    required this.distanceKm,
    required this.rating,
    required this.reviewCount,
    required this.phone,
    required this.isOpen,
    required this.currentNumber,
    required this.lastToken,
    required this.services,
    this.photoUrl = '',
    this.openTime = '9:00 AM',
    this.closeTime = '9:00 PM',
    this.barbers = const [],
    this.latitude,
    this.longitude,
    this.upiId = '',
    this.whatsapp = '',
    this.barberQueues = const [],
  });

  final String id;
  final String name;

  /// Neighbourhood / road inside the city. Mutable so the owner panel
  /// can correct it; old backend JSON may not send it ('' then).
  String area;

  /// City the salon is in (backend key 'city'). '' when unknown — old
  /// JSON without the key must still parse, hence the '' default.
  String city;

  /// Sample distance in km, used when the user's real location is not
  /// available (permission denied or unavailable).
  final double distanceKm;
  double rating;
  int reviewCount;
  final String phone;
  bool isOpen;

  /// Token number being served right now. 0 means nobody is being served.
  int currentNumber;

  /// Last token number issued for today.
  int lastToken;

  List<SalonService> services;

  /// Photo URL, or a data URI (data:image/jpeg;base64,...) when the owner
  /// uploaded a photo through the backend. Empty for the sample salons —
  /// the UI shows a gradient cover with the salon's initial instead.
  /// Mutable so the owner panel can change it.
  String photoUrl;

  final String openTime;
  final String closeTime;

  /// Barbers working at this salon. A customer picks one when booking.
  List<String> barbers;

  /// Approximate sample coordinates (small-town area). Marked sample in
  /// data.dart; used for GPS distance and the Directions link. Mutable so
  /// the owner can set the real shop location from the panel.
  double? latitude;
  double? longitude;

  /// UPI ID for the optional advance. Empty means pay-at-salon only.
  String upiId;

  /// WhatsApp number for the salon. Falls back to [phone] in the UI.
  String whatsapp;

  /// Per-barber queues from the backend; empty = salon-level queue only.
  List<BarberQueue> barberQueues;

  BarberQueue? queueForBarber(String barber) {
    for (final queue in barberQueues) {
      if (queue.barber == barber) return queue;
    }
    return null;
  }

  /// People still waiting behind the person being served.
  int get waiting {
    if (!isOpen || currentNumber == 0) return 0;
    final count = lastToken - currentNumber;
    return count < 0 ? 0 : count;
  }

  bool get queueEmpty =>
      !isOpen || currentNumber == 0 || currentNumber > lastToken;

  int get cheapestPrice => services.isEmpty
      ? 0
      : services.map((s) => s.price).reduce((a, b) => a < b ? a : b);

  String get hoursText => '$openTime – $closeTime';

  /// "Station Road, Aurangabad" — whichever parts are known.
  String get placeText =>
      [area, city].where((part) => part.trim().isNotEmpty).join(', ');

  factory Salon.fromJson(Map<String, dynamic> json) {
    return Salon(
      id: _jsonString(json['id']),
      name: _jsonString(json['name']),
      area: _jsonString(json['area']),
      city: _jsonString(json['city']),
      distanceKm: _jsonDouble(json['distance_km']),
      rating: _jsonDouble(json['rating']),
      reviewCount: _jsonInt(json['review_count']),
      phone: _jsonString(json['phone']),
      isOpen: _jsonBool(json['is_open'], true),
      currentNumber: _jsonInt(json['current_number']),
      lastToken: _jsonInt(json['last_token']),
      services: _jsonMapList(json['services'])
          .map(SalonService.fromJson)
          .toList(),
      photoUrl: _jsonString(json['photo_url']),
      openTime: _jsonString(json['open_time'], '9:00 AM'),
      closeTime: _jsonString(json['close_time'], '9:00 PM'),
      barbers: _jsonStringList(json['barbers']),
      latitude: _jsonDoubleOrNull(json['latitude']),
      longitude: _jsonDoubleOrNull(json['longitude']),
      upiId: _jsonString(json['upi_id']),
      whatsapp: _jsonString(
        json['whatsapp'] ?? json['whatsapp_number'],
      ),
      barberQueues: _jsonMapList(json['barber_queues'])
          .map(BarberQueue.fromJson)
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'area': area,
    'city': city,
    'distance_km': distanceKm,
    'rating': rating,
    'review_count': reviewCount,
    'phone': phone,
    'is_open': isOpen,
    'current_number': currentNumber,
    'last_token': lastToken,
    'services': services.map((s) => s.toJson()).toList(),
    'photo_url': photoUrl,
    'open_time': openTime,
    'close_time': closeTime,
    'barbers': barbers,
    'latitude': latitude,
    'longitude': longitude,
    'upi_id': upiId,
    'whatsapp': whatsapp,
    'barber_queues': barberQueues.map((q) => q.toJson()).toList(),
  };
}

class Booking {
  const Booking({
    this.id = '',
    required this.salonId,
    required this.serviceName,
    required this.token,
    this.customerName = '',
    this.customerPhone = '',
    this.barber = '',
    this.timeSlot = '',
    this.status = 'waiting',
    this.autoAssigned = false,
  });

  /// Server id when the booking came from the backend, '' for local demo.
  final String id;
  final String salonId;
  final String serviceName;
  final int token;
  final String customerName;
  final String customerPhone;
  final String barber;
  final String timeSlot;

  /// waiting, done, skipped, no-show or cancelled.
  final String status;

  /// True when the customer picked "any barber" and [barber] was assigned
  /// automatically (by the backend, or locally in demo mode).
  final bool autoAssigned;

  Booking copyWith({String? status, String? barber, bool? autoAssigned}) {
    return Booking(
      id: id,
      salonId: salonId,
      serviceName: serviceName,
      token: token,
      customerName: customerName,
      customerPhone: customerPhone,
      barber: barber ?? this.barber,
      timeSlot: timeSlot,
      status: status ?? this.status,
      autoAssigned: autoAssigned ?? this.autoAssigned,
    );
  }

  factory Booking.fromJson(Map<String, dynamic> json) {
    // The assigned barber normally comes back in 'barber'; accept
    // 'assigned_barber' too so the name shows either way.
    final rawBarber = _jsonString(json['barber']);
    final barber = (rawBarber.isEmpty || rawBarber == anyBarber)
        ? _jsonString(json['assigned_barber'], rawBarber)
        : rawBarber;
    return Booking(
      id: _jsonString(json['id']),
      salonId: _jsonString(json['salon_id']),
      serviceName: _jsonString(json['service_name']),
      token: _jsonInt(json['token']),
      customerName: _jsonString(json['customer_name']),
      customerPhone: _jsonString(json['customer_phone']),
      barber: barber,
      timeSlot: _jsonString(json['time_slot']),
      status: _jsonString(json['status'], 'waiting'),
      autoAssigned: _jsonBool(json['auto_assigned']),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'salon_id': salonId,
    'service_name': serviceName,
    'token': token,
    'customer_name': customerName,
    'customer_phone': customerPhone,
    'barber': barber,
    'time_slot': timeSlot,
    'status': status,
    'auto_assigned': autoAssigned,
  };
}

class Review {
  const Review({required this.name, required this.stars, required this.text});

  final String name;
  final int stars;
  final String text;

  factory Review.fromJson(Map<String, dynamic> json) {
    return Review(
      name: _jsonString(json['name']),
      stars: _jsonInt(json['stars'], 5),
      text: _jsonString(json['text']),
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'stars': stars,
    'text': text,
  };
}
