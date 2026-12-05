import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:tennis_booking/features/booking/domain/availability.dart';
import 'package:tennis_booking/features/booking/domain/booking_failures.dart';
import 'package:tennis_booking/features/booking/domain/booking_policy.dart';
import 'package:tennis_booking/features/booking/domain/court_block.dart';
import 'package:tennis_booking/features/booking/domain/slot_ref.dart';

void main() {
  group('código da reserva', () {
    test(
      'é gerado no formato TN-XXXX-XXXX-XXXX-XXXX sem caracteres ambíguos',
      () {
        final random = Random(1);
        for (var i = 0; i < 200; i++) {
          final code = BookingPolicy.generateCode(random);
          expect(
            code,
            matches(RegExp(r'^TN-[A-HJ-NP-Z2-9]{4}(-[A-HJ-NP-Z2-9]{4}){3}$')),
          );
        }
      },
    );

    test('tem 80 bits: 16 caracteres de um alfabeto de 32', () {
      // 4 caracteres (20 bits) seriam fáceis de adivinhar.
      final codes = {
        for (var i = 0; i < 500; i++)
          BookingPolicy.generateCode(Random.secure()),
      };
      expect(codes.length, 500, reason: 'sem repetição em 500 códigos');
      expect(BookingPolicy.codeLength * 5, 80);
    });

    test('normaliza minúsculas, espaços e falta dos traços', () {
      const code = 'TN-4K7Q-9XM2-B3HD-PW6A';
      expect(BookingPolicy.normalizeCode('tn-4k7q-9xm2-b3hd-pw6a'), code);
      expect(BookingPolicy.normalizeCode(' tn 4k7q 9xm2 b3hd pw6a '), code);
      expect(BookingPolicy.normalizeCode('TN4K7Q9XM2B3HDPW6A'), code);
    });

    test('rejeita códigos inválidos, inclusive os antigos de 4 caracteres', () {
      expect(BookingPolicy.normalizeCode(''), isNull);
      expect(BookingPolicy.normalizeCode('TN-4K7Q'), isNull);
      expect(BookingPolicy.normalizeCode('TN-4K7Q-9XM2-B3HD'), isNull);
      expect(BookingPolicy.normalizeCode('XX-4K7Q-9XM2-B3HD-PW6A'), isNull);
      expect(BookingPolicy.normalizeCode('TN-0O1I-9XM2-B3HD-PW6A'), isNull);
    });

    test('a impressão digital é um SHA-256 que não revela o código', () {
      const code = 'TN-4K7Q-9XM2-B3HD-PW6A';
      final hash = BookingPolicy.codeHash(code);

      expect(hash, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(hash, isNot(contains('4K7Q')));
      expect(BookingPolicy.codeHash(code), hash, reason: 'é determinística');
      expect(BookingPolicy.codeHash('TN-4K7Q-9XM2-B3HD-PW6B'), isNot(hash));
    });
  });

  group('telefone', () {
    test('aceita celular e fixo com DDD, com ou sem formatação', () {
      expect(BookingPolicy.normalizePhone('(31) 98812-3401'), '31988123401');
      expect(BookingPolicy.normalizePhone('3133334444'), '3133334444');
    });

    test('remove o código do país', () {
      expect(BookingPolicy.normalizePhone('+55 31 98812-3401'), '31988123401');
    });

    test('rejeita números sem DDD ou curtos demais', () {
      expect(BookingPolicy.normalizePhone('98812-3401'), isNull);
      expect(BookingPolicy.normalizePhone('123'), isNull);
      expect(BookingPolicy.normalizePhone('0988123401'), isNull);
    });
  });

  group('nome', () {
    test('exige nome completo e limpa espaços', () {
      expect(BookingPolicy.normalizeName('  Maria   Souza '), 'Maria Souza');
      expect(BookingPolicy.normalizeName('Maria'), isNull);
      expect(BookingPolicy.normalizeName('M S'), isNull);
    });

    test('validateClient lança com mensagem útil', () {
      expect(
        () => BookingPolicy.validateClient(name: 'Maria', phone: '31988123401'),
        throwsA(isA<InvalidBookingData>()),
      );
      expect(
        () => BookingPolicy.validateClient(name: 'Maria Souza', phone: '1'),
        throwsA(isA<InvalidBookingData>()),
      );
    });
  });

  group('horários', () {
    final now = DateTime(2026, 10, 31, 14, 20);

    test('um horário que já começou é passado', () {
      expect(
        BookingPolicy.isPast(
          SlotRef(courtId: 'ouro', date: now, hour: 14),
          now,
        ),
        isTrue,
      );
      expect(
        BookingPolicy.isPast(
          SlotRef(courtId: 'ouro', date: now, hour: 15),
          now,
        ),
        isFalse,
      );
    });

    test('só as horas entre 7h e 21h estão dentro do expediente', () {
      bool open(int h) => BookingPolicy.isWithinOpeningHours(
        SlotRef(courtId: 'ouro', date: now, hour: h),
      );
      expect(open(6), isFalse);
      expect(open(7), isTrue);
      expect(open(21), isTrue);
      expect(open(22), isFalse);
    });

    test('o id do horário é estável e único por quadra, data e hora', () {
      final a = SlotRef(
        courtId: 'ouro',
        date: DateTime(2026, 11, 3, 9),
        hour: 7,
      );
      expect(a.id, 'ouro_20261103_07');
      expect(a, SlotRef(courtId: 'ouro', date: DateTime(2026, 11, 3), hour: 7));
    });
  });

  group('disponibilidade', () {
    final now = DateTime(2026, 10, 31, 14, 20);
    final today = DateTime(2026, 10, 31);
    SlotRef slot(String court, int hour, [DateTime? date]) =>
        SlotRef(courtId: court, date: date ?? today, hour: hour);

    final availability = Availability(
      booked: [slot('ouro', 15)],
      blocks: [CourtBlock(slot: slot('ouro', 20))],
    );

    test('classifica reservado, bloqueado, passado e livre', () {
      expect(availability.statusOf(slot('ouro', 15), now), SlotStatus.booked);
      expect(availability.statusOf(slot('ouro', 20), now), SlotStatus.blocked);
      expect(availability.statusOf(slot('ouro', 10), now), SlotStatus.past);
      expect(availability.statusOf(slot('ouro', 16), now), SlotStatus.free);
    });

    test('horas livres excluem passado, reservado e bloqueado', () {
      expect(availability.freeHours('ouro', today, now), [16, 17, 18, 19, 21]);
    });

    test('próxima hora livre pula para o dia seguinte se hoje acabou', () {
      final full = Availability(
        booked: [for (var h = 15; h < 22; h++) slot('ouro', h)],
      );
      final next = full.nextFree('ouro', now);
      expect(next?.date, DateTime(2026, 11, 1));
      expect(next?.hour, 7);
    });

    test('ocupação conta tudo que não está livre', () {
      // 15 horas no dia; livres: 16,17,18,19,21 => 10 ocupadas.
      expect(
        availability.occupancy('ouro', today, now),
        closeTo(10 / 15, 1e-9),
      );
    });
  });
}
