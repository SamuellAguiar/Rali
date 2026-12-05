import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tennis_booking/features/admin/data/firestore_admin_repository.dart';
import 'package:tennis_booking/features/booking/data/firestore_booking_repository.dart';
import 'package:tennis_booking/features/booking/domain/slot_ref.dart';

import '../../helpers/pump_app.dart';

void main() {
  late FakeFirebaseFirestore db;
  late FirestoreAdminRepository admin;

  Future<void> book(String venue, DateTime date, int hour, String phone) =>
      FirestoreBookingRepository(
        db,
        venueId: venue,
        clock: () => DateTime(2026, 10, 1),
      ).createBooking(
        slot: SlotRef(courtId: 'ouro', date: date, hour: hour),
        clientName: 'Maria Souza',
        clientPhone: phone,
      );

  setUp(() async {
    db = FakeFirebaseFirestore();
    admin = FirestoreAdminRepository(db, venueId: 'rali');
    await seedVenue(db);
    await seedVenue(db, id: 'outra', name: 'Outra Arena');
    await admin.ensureDefaultCourts();
    await FirestoreAdminRepository(db, venueId: 'outra').ensureDefaultCourts();
    await book('rali', DateTime(2026, 10, 25), 10, '31911110000');
    await book('rali', DateTime(2026, 10, 31), 10, '31922220000');
    await book('rali', DateTime(2026, 11, 6), 11, '31933330000');
    await book('rali', DateTime(2026, 11, 20), 12, '31944440000');
    await book('outra', DateTime(2026, 10, 31), 13, '31955550000');
  });

  test('sem período traz todas as reservas do espaço, e só dele', () async {
    final all = await admin.watchBookings().first;

    expect(all.map((b) => b.clientPhone), [
      '31911110000',
      '31922220000',
      '31933330000',
      '31944440000',
    ]);
  });

  test(
    'com período traz só os dias dentro dele, incluindo as pontas',
    () async {
      final week = await admin
          .watchBookings(
            from: DateTime(2026, 10, 31),
            to: DateTime(2026, 11, 6),
          )
          .first;

      expect(week.map((b) => b.clientPhone), ['31922220000', '31933330000']);
    },
  );

  test('só com o início ou só com o fim também funciona', () async {
    final from = await admin.watchBookings(from: DateTime(2026, 11, 1)).first;
    final to = await admin.watchBookings(to: DateTime(2026, 10, 25)).first;

    expect(from.map((b) => b.clientPhone), ['31933330000', '31944440000']);
    expect(to.map((b) => b.clientPhone), ['31911110000']);
  });
}
