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
      name: json['name'] as String? ?? '',
      price: (json['price'] as num?)?.toInt() ?? 0,
      minutes: (json['minutes'] as num?)?.toInt() ?? 20,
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
      barber: json['barber'] as String? ?? '',
      nowServing: (json['now_serving'] as num?)?.toInt() ?? 0,
      waiting: (json['waiting'] as num?)?.toInt() ?? 0,
      nextToken: (json['next_token'] as num?)?.toInt() ?? 0,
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
  final String area;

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

  factory Salon.fromJson(Map<String, dynamic> json) {
    return Salon(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      area: json['area'] as String? ?? '',
      distanceKm: (json['distance_km'] as num?)?.toDouble() ?? 0,
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (json['review_count'] as num?)?.toInt() ?? 0,
      phone: json['phone'] as String? ?? '',
      isOpen: json['is_open'] as bool? ?? true,
      currentNumber: (json['current_number'] as num?)?.toInt() ?? 0,
      lastToken: (json['last_token'] as num?)?.toInt() ?? 0,
      services:
          (json['services'] as List<dynamic>? ?? [])
              .map(
                (s) => SalonService.fromJson(s as Map<String, dynamic>),
              )
              .toList(),
      photoUrl: json['photo_url'] as String? ?? '',
      openTime: json['open_time'] as String? ?? '9:00 AM',
      closeTime: json['close_time'] as String? ?? '9:00 PM',
      barbers:
          (json['barbers'] as List<dynamic>? ?? [])
              .map((b) => b.toString())
              .toList(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      upiId: json['upi_id'] as String? ?? '',
      whatsapp:
          json['whatsapp'] as String? ??
          json['whatsapp_number'] as String? ??
          '',
      barberQueues:
          (json['barber_queues'] as List<dynamic>? ?? [])
              .whereType<Map<String, dynamic>>()
              .map(BarberQueue.fromJson)
              .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'area': area,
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
    final rawBarber = json['barber'] as String? ?? '';
    final barber = (rawBarber.isEmpty || rawBarber == anyBarber)
        ? (json['assigned_barber'] as String? ?? rawBarber)
        : rawBarber;
    return Booking(
      id: json['id']?.toString() ?? '',
      salonId: json['salon_id'] as String? ?? '',
      serviceName: json['service_name'] as String? ?? '',
      token: (json['token'] as num?)?.toInt() ?? 0,
      customerName: json['customer_name'] as String? ?? '',
      customerPhone: json['customer_phone'] as String? ?? '',
      barber: barber,
      timeSlot: json['time_slot'] as String? ?? '',
      status: json['status'] as String? ?? 'waiting',
      autoAssigned: json['auto_assigned'] as bool? ?? false,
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
      name: json['name'] as String? ?? '',
      stars: (json['stars'] as num?)?.toInt() ?? 5,
      text: json['text'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'stars': stars,
    'text': text,
  };
}
