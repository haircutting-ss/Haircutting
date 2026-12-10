import 'package:flutter/foundation.dart';

import 'data.dart';
import 'models.dart';

/// Holds all app state for the demo. Everything is local for now; later this
/// same shape can be backed by a server so the queue is live across phones.
class HaircuttingStore extends ChangeNotifier {
  HaircuttingStore({List<Salon>? salons}) : salons = salons ?? sampleSalons();

  final List<Salon> salons;
  Booking? booking;
  bool ratingGiven = false;

  Salon salonById(String id) => salons.firstWhere((s) => s.id == id);

  Salon? get bookedSalon =>
      booking == null ? null : salonById(booking!.salonId);

  /// Books a token at [salon]. Returns null when the salon is closed.
  Booking? book(Salon salon, SalonService service) {
    if (!salon.isOpen) return null;
    salon.lastToken += 1;
    if (salon.currentNumber == 0) {
      salon.currentNumber = salon.lastToken;
    }
    booking = Booking(
      salonId: salon.id,
      serviceName: service.name,
      token: salon.lastToken,
    );
    ratingGiven = false;
    notifyListeners();
    return booking;
  }

  void cancelBooking() {
    booking = null;
    ratingGiven = false;
    notifyListeners();
  }

  /// Salon panel action: the current customer is done, call the next number.
  void nextNumber(Salon salon) {
    if (!salon.isOpen || salon.queueEmpty) return;
    salon.currentNumber += 1;
    notifyListeners();
  }

  void setOpen(Salon salon, bool open) {
    salon.isOpen = open;
    if (!open) {
      salon.currentNumber = 0;
      salon.lastToken = 0;
    }
    notifyListeners();
  }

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

  void giveRating(int stars) {
    final salon = bookedSalon;
    if (salon == null || ratingGiven || stars < 1 || stars > 5) return;
    final total = salon.rating * salon.reviewCount + stars;
    salon.reviewCount += 1;
    salon.rating = total / salon.reviewCount;
    ratingGiven = true;
    notifyListeners();
  }
}
