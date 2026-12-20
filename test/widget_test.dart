import 'package:flutter_test/flutter_test.dart';
import 'package:hulma_hulam/auth_store.dart';
import 'package:hulma_hulam/models.dart';
import 'package:hulma_hulam/store.dart';

void main() {
  test('detects overlapping bookings for the same gear', () {
    final s = AppStore();
    final g = s.gears.first;
    final today = DateTime.now();
    final r = s.newRental(
      renterName: 'T',
      contact: 'x',
      gearId: g.id,
      start: today.add(const Duration(days: 20)),
      end: today.add(const Duration(days: 22)),
      totalFee: 1,
      paid: false,
      status: RentalStatus.reserved,
      notes: '',
    );
    s.saveRental(r, isNew: true);
    expect(s.conflictFor(g.id, today.add(const Duration(days: 22)), today.add(const Duration(days: 24))), isNotNull);
    expect(s.conflictFor(g.id, today.add(const Duration(days: 23)), today.add(const Duration(days: 24))), isNull);
  });

  test('accepts only gmail addresses', () {
    expect(validateGmail('juan@gmail.com'), isNull);
    expect(validateGmail(' Juan.Cruz+x@Gmail.com '), isNull);
    expect(validateGmail('juan@yahoo.com'), isNotNull);
    expect(validateGmail('juan@gmail.co'), isNotNull);
    expect(validateGmail(''), isNotNull);
  });
}
