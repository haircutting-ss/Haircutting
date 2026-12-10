import 'package:flutter_test/flutter_test.dart';
import 'package:haircutting_app/main.dart';
import 'package:haircutting_app/store.dart';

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
}
