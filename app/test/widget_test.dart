import 'package:flutter_test/flutter_test.dart';
import 'package:haircutting_app/main.dart';
import 'package:haircutting_app/models.dart';
import 'package:haircutting_app/notifications.dart';
import 'package:haircutting_app/store.dart';

/// Records notifications instead of showing them, for tests.
class _RecordingNotifications extends NotificationService {
  final List<String> shown = [];

  @override
  Future<void> showTurnNext({required String salonName}) async {
    shown.add(salonName);
  }
}

void main() {
  testWidgets('shows nearby salons with open and closed badges', (
    tester,
  ) async {
    await tester.pumpWidget(const HaircuttingApp());
    await tester.pumpAndSettle();

    expect(find.text('Nearby salons'), findsOneWidget);
    expect(find.text('Royal Look Salon'), findsOneWidget);
    expect(find.text('Open'), findsWidgets);
  });

  test('booking gives the next token and live queue moves with Next', () {
    final store = HaircuttingStore();
    final salon = store.salons.first; // Royal Look: serving 7, last token 11.

    final booking = store.book(salon, salon.services.first);
    expect(booking, isNotNull);
    expect(booking!.token, 12);
    expect(store.peopleAhead(), 4);
    expect(store.isMyTurn, isFalse);

    for (var i = 0; i < 5; i++) {
      store.nextNumber(salon);
    }
    expect(salon.currentNumber, 12);
    expect(store.isMyTurn, isTrue);

    store.nextNumber(salon);
    expect(store.isDone, isTrue);

    final before = salon.reviewCount;
    store.giveRating(5);
    expect(salon.reviewCount, before + 1);
    expect(store.ratingGiven, isTrue);
  });

  test('closed salon cannot be booked', () {
    final store = HaircuttingStore();
    final closed = store.salons.firstWhere((s) => !s.isOpen);
    expect(store.book(closed, closed.services.first), isNull);
    expect(store.booking, isNull);
  });

  test('customer name and phone validation', () {
    expect(validateCustomerName(''), isNotNull);
    expect(validateCustomerName('A'), isNotNull);
    expect(validateCustomerName('Sat Patel'), isNull);
    expect(validateCustomerPhone(''), isNotNull);
    expect(validateCustomerPhone('12345'), isNotNull);
    expect(validateCustomerPhone('9876543210'), isNull);
    expect(validateCustomerPhone('+91 98765 43210'), isNull);
  });

  test('booking stores barber, slot, name and phone', () {
    final store = HaircuttingStore();
    final salon = store.salons.first; // Royal Look: serving 7, last token 11.

    final booking = store.book(
      salon,
      salon.services.first,
      customerName: 'Sat Patel',
      customerPhone: '9876543210',
      barber: 'Ramesh',
      timeSlot: '4:00 PM',
    );
    expect(booking, isNotNull);
    expect(booking!.token, 12);
    expect(booking.barber, 'Ramesh');
    expect(booking.timeSlot, '4:00 PM');
    expect(booking.customerName, 'Sat Patel');
    expect(booking.customerPhone, '9876543210');
    expect(
      store.todayBookings.any(
        (b) => b.token == 12 && b.salonId == salon.id,
      ),
      isTrue,
    );
  });

  test('booking survives restart via saved persistence', () async {
    final persistence = MemoryBookingPersistence();
    final store = HaircuttingStore(persistence: persistence);
    final salon = store.salons.first;
    store.book(
      salon,
      salon.services.first,
      customerName: 'Sat Patel',
      customerPhone: '9876543210',
      barber: 'Ramesh',
      timeSlot: '4:00 PM',
    );

    final restored = HaircuttingStore(persistence: persistence);
    await restored.init();
    expect(restored.booking, isNotNull);
    expect(restored.booking!.token, 12);
    expect(restored.booking!.customerName, 'Sat Patel');
    expect(restored.booking!.barber, 'Ramesh');
    expect(restored.booking!.timeSlot, '4:00 PM');
  });

  test('skip and no-show mark the current booking and move the queue', () {
    final store = HaircuttingStore();
    final salon = store.salons.first; // Serving 7.

    store.skipCurrent(salon);
    expect(salon.currentNumber, 8);
    expect(
      store.todayBookings
          .firstWhere((b) => b.salonId == salon.id && b.token == 7)
          .status,
      'skipped',
    );

    store.markNoShow(salon);
    expect(salon.currentNumber, 9);
    expect(
      store.todayBookings
          .firstWhere((b) => b.salonId == salon.id && b.token == 8)
          .status,
      'no-show',
    );

    store.nextNumber(salon);
    expect(salon.currentNumber, 10);
    expect(
      store.todayBookings
          .firstWhere((b) => b.salonId == salon.id && b.token == 9)
          .status,
      'done',
    );
  });

  test('rating with written review adds a review', () {
    final store = HaircuttingStore();
    final salon = store.salons.first;
    store.book(
      salon,
      salon.services.first,
      customerName: 'Sat Patel',
      customerPhone: '9876543210',
    );
    for (var i = 0; i < 6; i++) {
      store.nextNumber(salon);
    }
    expect(store.isDone, isTrue);

    final before = store.reviewsFor(salon).length;
    final reviewCountBefore = salon.reviewCount;
    store.giveRating(5, text: 'Great haircut', name: 'Sat Patel');
    expect(store.reviewsFor(salon).length, before + 1);
    expect(store.reviewsFor(salon).last.text, 'Great haircut');
    expect(store.reviewsFor(salon).last.stars, 5);
    expect(salon.reviewCount, reviewCountBefore + 1);
  });

  test('notification fires when the turn is 2 numbers away', () {
    final notifications = _RecordingNotifications();
    final store = HaircuttingStore(notifications: notifications);
    final salon = store.salons.first; // Serving 7, my token will be 12.
    store.book(salon, salon.services.first);

    expect(notifications.shown, isEmpty);
    store.nextNumber(salon); // Serving 8, 3 ahead.
    store.nextNumber(salon); // Serving 9, 2 ahead.
    expect(notifications.shown, isEmpty);
    store.nextNumber(salon); // Serving 10, 1 ahead: turn is next.
    expect(notifications.shown, ['Royal Look Salon']);
    store.nextNumber(salon); // Serving 11, my turn next after current.
    expect(notifications.shown.length, 1);
  });

  test('owner login in demo mode only opens that salon', () async {
    final store = HaircuttingStore();
    expect(await store.loginOwner('royal-look', 'wrong'), isFalse);
    expect(store.isOwnerLoggedIn, isFalse);
    expect(await store.loginOwner('no-such-salon', 'demo1234'), isFalse);

    expect(await store.loginOwner('royal-look', 'demo1234'), isTrue);
    expect(store.isOwnerLoggedIn, isTrue);
    expect(store.ownerSalonId, 'royal-look');
    expect(store.ownerSalon?.name, 'Royal Look Salon');

    store.logoutOwner();
    expect(store.isOwnerLoggedIn, isFalse);
    expect(store.ownerSalon, isNull);
  });
}
