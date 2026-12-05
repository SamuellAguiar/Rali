import 'dart:math';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tennis_booking/features/admin/data/firestore_admin_repository.dart';
import 'package:tennis_booking/features/booking/data/firestore_booking_repository.dart';
import 'package:tennis_booking/features/booking/domain/booking.dart';
import 'package:tennis_booking/features/booking/domain/booking_failures.dart';
import 'package:tennis_booking/features/booking/domain/booking_policy.dart';
import 'package:tennis_booking/features/booking/domain/court.dart';
import 'package:tennis_booking/features/booking/domain/slot_ref.dart';

import '../../helpers/pump_app.dart';

void main() {
  final now = DateTime(2026, 10, 31, 14, 20);
  final today = DateTime(2026, 10, 31);
  final tomorrow = DateTime(2026, 11, 1);

  late FakeFirebaseFirestore db;
  late FirestoreBookingRepository repo;
  late FirestoreAdminRepository admin;

  SlotRef slot(String court, int hour, [DateTime? date]) =>
      SlotRef(courtId: court, date: date ?? today, hour: hour);

  Future<Booking> book(
    SlotRef s, {
    String name = 'Maria Souza',
    String phone = '(31) 98812-3401',
  }) => repo.createBooking(slot: s, clientName: name, clientPhone: phone);

  setUp(() async {
    db = FakeFirebaseFirestore();
    repo = FirestoreBookingRepository(
      db,
      venueId: 'rali',
      clock: () => now,
      random: Random(7),
    );
    admin = FirestoreAdminRepository(db, venueId: 'rali');
    await seedVenue(db);
    await admin.ensureDefaultCourts();
  });

  group('quadras', () {
    test('as quadras de exemplo são criadas uma única vez', () async {
      await admin.ensureDefaultCourts();

      final courts = await repo.watchCourts().first;

      expect(courts.map((c) => c.title), [
        'Quadra Ouro',
        'Quadra Pedra-sabão',
        'Quadra Itacolomi',
      ]);
    });

    test(
      'quadra desativada some para o cliente e não aceita reserva',
      () async {
        await admin.setCourtActive('ouro', active: false);

        expect((await repo.watchCourts().first).map((c) => c.id), [
          'pedra-sabao',
          'itacolomi',
        ]);
        expect((await repo.watchCourts(onlyActive: false).first).length, 3);
        await expectLater(
          book(slot('ouro', 16)),
          throwsA(isA<SlotUnavailable>()),
        );
      },
    );

    test('nova quadra recebe um id sem acentos e a próxima ordem', () async {
      await admin.addCourt(name: 'Pôr do Sol', surface: CourtSurface.grama);

      final courts = await repo.watchCourts(onlyActive: false).first;

      expect(courts.last.id, 'por-do-sol');
      expect(courts.last.order, 3);
    });
  });

  group('criar reserva', () {
    test('grava reserva, trava do horário, bilhete do dia e prova', () async {
      final booking = await book(slot('ouro', 16));

      expect(
        booking.code,
        matches(RegExp(r'^TN-[A-Z2-9]{4}(-[A-Z2-9]{4}){3}$')),
      );
      expect(booking.clientPhone, '31988123401');
      expect(booking.courtTitle, 'Quadra Ouro');
      expect(booking.isActive, isTrue);
      expect(
        (await venueCol(db, 'slots').doc('ouro_20261031_16').get()).exists,
        isTrue,
      );
      expect(
        (await db.collection('bookings').doc(booking.code).get()).exists,
        isTrue,
      );
      final hash = BookingPolicy.codeHash(booking.code);
      final ticket = await venueCol(
        db,
        'clientDays',
      ).doc('31988123401_20261031_1').get();
      expect(ticket.data()!['bookingHash'], hash);
      final proof = await venueCol(db, 'proofs').doc(hash).get();
      expect(proof.data()!['token'], booking.code);
      expect(proof.data()!['ticketId'], '31988123401_20261031_1');
    });

    test('a trava pública não guarda o código nem dado pessoal', () async {
      final booking = await book(slot('ouro', 16));

      final slotDoc = await venueCol(db, 'slots').doc('ouro_20261031_16').get();
      expect(slotDoc.data()!.keys.toSet(), {
        'courtId',
        'date',
        'hour',
        'bookingHash',
      });
      expect(slotDoc.data()!.toString(), isNot(contains(booking.code)));
      expect(slotDoc.data()!.toString(), isNot(contains('31988123401')));
    });

    test('cancelar libera a trava, o bilhete e apaga a prova', () async {
      final booking = await book(slot('ouro', 16));
      final hash = BookingPolicy.codeHash(booking.code);

      await repo.cancelBooking(booking.code);

      expect(
        (await venueCol(db, 'slots').doc('ouro_20261031_16').get()).exists,
        isFalse,
      );
      expect(
        (await venueCol(
          db,
          'clientDays',
        ).doc('31988123401_20261031_1').get()).exists,
        isFalse,
      );
      expect((await venueCol(db, 'proofs').doc(hash).get()).exists, isFalse);
      final stored = await db.collection('bookings').doc(booking.code).get();
      expect(stored.data()!['status'], 'cancelled');
      // O bilhete devolvido permite reservar de novo.
      await book(slot('ouro', 16), name: 'Outra Pessoa');
    });

    test('nunca há duas reservas ativas no mesmo horário', () async {
      await book(slot('ouro', 16));

      await expectLater(
        book(slot('ouro', 16), name: 'João Pereira', phone: '31999990000'),
        throwsA(isA<SlotUnavailable>()),
      );
      // Mesma hora em outra quadra ou outro dia continua livre.
      await book(slot('pedra-sabao', 16), phone: '31999990000');
      await book(slot('ouro', 16, tomorrow), phone: '31999990000');
    });

    // A disputa simultânea pelo mesmo horário é resolvida pelas transações do
    // Firestore (o fake não simula conflito entre transações). Ela é verificada
    // contra o emulador em `tools/firestore_rules_test` (npm test).

    test('o mesmo cliente tem no máximo 2 reservas por dia', () async {
      await book(slot('ouro', 15));
      await book(slot('ouro', 16));

      await expectLater(
        book(slot('ouro', 17)),
        throwsA(isA<DailyLimitReached>()),
      );
      // Outro dia e outro cliente não são afetados.
      await book(slot('ouro', 17, tomorrow));
      await book(slot('ouro', 17), name: 'João Pereira', phone: '31999990000');
    });

    test(
      'o telefone com formatação diferente conta como o mesmo cliente',
      () async {
        await book(slot('ouro', 15), phone: '+55 31 98812-3401');
        await book(slot('ouro', 16), phone: '31988123401');

        await expectLater(
          book(slot('ouro', 17), phone: '(31) 98812 3401'),
          throwsA(isA<DailyLimitReached>()),
        );
      },
    );

    test('recusa horário passado e fora do expediente', () async {
      await expectLater(
        book(slot('ouro', 14)),
        throwsA(isA<SlotUnavailable>()),
      );
      await expectLater(
        book(slot('ouro', 22, tomorrow)),
        throwsA(isA<SlotUnavailable>()),
      );
      await expectLater(
        book(slot('ouro', 6, tomorrow)),
        throwsA(isA<SlotUnavailable>()),
      );
    });

    test('recusa quadra inexistente e dados inválidos', () async {
      await expectLater(
        book(slot('nao-existe', 16)),
        throwsA(isA<SlotUnavailable>()),
      );
      await expectLater(
        book(slot('ouro', 16), name: 'Maria'),
        throwsA(isA<InvalidBookingData>()),
      );
      await expectLater(
        book(slot('ouro', 16), phone: '123'),
        throwsA(isA<InvalidBookingData>()),
      );
    });
  });

  group('bloqueios', () {
    test('horário bloqueado não pode ser reservado', () async {
      await admin.blockSlot(slot('ouro', 20), reason: 'Rede');

      await expectLater(
        book(slot('ouro', 20)),
        throwsA(isA<SlotUnavailable>()),
      );
      final blocks = await repo.watchBlocks(today, today).first;
      // O motivo não vai no bloqueio público: fica numa anotação do dono.
      expect(blocks.single.slot, slot('ouro', 20));
      expect((await admin.watchBlockNotes().first)['ouro_20261031_20'], 'Rede');
      final blockDoc = await venueCol(
        db,
        'blocks',
      ).doc('ouro_20261031_20').get();
      expect(blockDoc.data()!.containsKey('reason'), isFalse);
    });

    test('horário reservado não pode ser bloqueado', () async {
      await book(slot('ouro', 16));

      await expectLater(
        admin.blockSlot(slot('ouro', 16)),
        throwsA(isA<SlotUnavailable>()),
      );
    });

    test('desbloquear libera o horário', () async {
      await admin.blockSlot(slot('ouro', 20));
      await admin.unblockSlot(slot('ouro', 20));

      await book(slot('ouro', 20));
    });
  });

  group('consultar e cancelar', () {
    test(
      'encontra a reserva pelo código, com qualquer capitalização',
      () async {
        final booking = await book(slot('ouro', 16));

        final found = await repo.findByCode(booking.code.toLowerCase());

        expect(found?.slot, slot('ouro', 16));
        expect(found?.clientName, 'Maria Souza');
        expect(await repo.findByCode('TN-ZZZZ'), isNull);
        expect(await repo.findByCode('lixo'), isNull);
      },
    );

    test('cancelar libera o horário e devolve o limite do dia', () async {
      final first = await book(slot('ouro', 15));
      await book(slot('ouro', 16));

      final cancelled = await repo.cancelBooking(first.code);

      expect(cancelled.status, BookingStatus.cancelled);
      expect((await repo.findByCode(first.code))?.isActive, isFalse);
      // O horário volta a ficar livre e o cliente pode reservar de novo.
      expect(await repo.watchBookedSlots(today, today).first, [
        slot('ouro', 16),
      ]);
      await book(slot('ouro', 17));
    });

    test('cancelar duas vezes ou um código inexistente falha', () async {
      final booking = await book(slot('ouro', 16));
      await repo.cancelBooking(booking.code);

      await expectLater(
        repo.cancelBooking(booking.code),
        throwsA(isA<AlreadyCancelled>()),
      );
      await expectLater(
        repo.cancelBooking('TN-ZZZZ'),
        throwsA(isA<BookingNotFound>()),
      );
      await expectLater(
        repo.cancelBooking('lixo'),
        throwsA(isA<BookingNotFound>()),
      );
    });
  });

  test('o proprietário vê reservas ativas e canceladas em ordem', () async {
    final a = await book(slot('ouro', 18));
    await book(slot('ouro', 16), phone: '31999990000');
    await repo.cancelBooking(a.code);

    final all = await admin.watchBookings().first;

    expect(all.map((b) => b.slot.hour), [16, 18]);
    expect(all.map((b) => b.isActive), [true, false]);
  });

  test('a consulta por período só traz horários dentro dele', () async {
    await book(slot('ouro', 16));
    await book(slot('ouro', 16, tomorrow));

    expect((await repo.watchBookedSlots(today, today).first).length, 1);
    expect((await repo.watchBookedSlots(today, tomorrow).first).length, 2);
  });
}
