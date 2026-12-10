class SalonService {
  const SalonService({
    required this.name,
    required this.price,
    required this.minutes,
  });

  final String name;
  final int price;
  final int minutes;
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
  });

  final String id;
  final String name;
  final String area;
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
}

class Booking {
  const Booking({
    required this.salonId,
    required this.serviceName,
    required this.token,
  });

  final String salonId;
  final String serviceName;
  final int token;
}
