/// Time slots a customer can pick when booking. The backend accepts the
/// same strings.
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
String? validateCustomerName(String value) {
  if (value.trim().isEmpty) return 'Please enter your name.';
  if (value.trim().length < 2) return 'Please enter your full name.';
  return null;
}

/// Returns an error message when [value] is not a usable phone number,
/// otherwise null. Accepts numbers with spaces, dashes or a +91 prefix.
String? validateCustomerPhone(String value) {
  final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return 'Please enter your phone number.';
  if (digits.length < 10) {
    return 'Please enter a valid 10-digit phone number.';
  }
  return null;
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

  final List<SalonService> services;

  /// Photo URL. Empty for the sample salons — the UI shows a coloured
  /// circle with the salon's initial instead. No AI images are used.
  final String photoUrl;

  final String openTime;
  final String closeTime;

  /// Barbers working at this salon. A customer picks one when booking.
  final List<String> barbers;

  /// Approximate sample coordinates (small-town area). Marked sample in
  /// data.dart; used for GPS distance and the Directions link.
  final double? latitude;
  final double? longitude;

  /// UPI ID for payment. Empty for the sample salons, so nothing is shown.
  final String upiId;

  /// People still waiting behind the person being served.
  int get waiting {
    if (!isOpen || currentNumber == 0) return 0;
    final count = lastToken - currentNumber;
    return count < 0 ? 0 : count;
  }

  bool get queueEmpty =>
      !isOpen || currentNumber == 0 || currentNumber > lastToken;

  int get cheapestPrice =>
      services.map((s) => s.price).reduce((a, b) => a < b ? a : b);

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

  /// waiting, done, skipped or no-show.
  final String status;

  Booking copyWith({String? status}) {
    return Booking(
      id: id,
      salonId: salonId,
      serviceName: serviceName,
      token: token,
      customerName: customerName,
      customerPhone: customerPhone,
      barber: barber,
      timeSlot: timeSlot,
      status: status ?? this.status,
    );
  }

  factory Booking.fromJson(Map<String, dynamic> json) {
    return Booking(
      id: json['id']?.toString() ?? '',
      salonId: json['salon_id'] as String? ?? '',
      serviceName: json['service_name'] as String? ?? '',
      token: (json['token'] as num?)?.toInt() ?? 0,
      customerName: json['customer_name'] as String? ?? '',
      customerPhone: json['customer_phone'] as String? ?? '',
      barber: json['barber'] as String? ?? '',
      timeSlot: json['time_slot'] as String? ?? '',
      status: json['status'] as String? ?? 'waiting',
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
