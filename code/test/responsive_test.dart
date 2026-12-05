import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tennis_booking/features/booking/data/firestore_booking_repository.dart';
import 'package:tennis_booking/features/booking/domain/slot_ref.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/pump_app.dart';

const _tablet = Size(820, 1180);

Future<void> _book(FakeFirebaseFirestore db, int hour, String name) =>
    FirestoreBookingRepository(
      db,
      venueId: 'rali',
      clock: () => testNow,
    ).createBooking(
      slot: SlotRef(courtId: 'ouro', date: DateTime(2026, 10, 31), hour: hour),
      clientName: name,
      clientPhone: '31988123401',
    );

void main() {
  group('cliente', () {
    for (final (name, size) in [
      ('celular', const Size(390, 844)),
      ('tablet', _tablet),
      ('computador', desktopSize),
    ]) {
      testWidgets('as telas do cliente cabem no $name', (tester) async {
        final db = FakeFirebaseFirestore();
        final app = await pumpApp(tester, db: db, size: size);
        expect(find.text('Escolha o dia e o horário.'), findsOneWidget);

        await app.go('/e/rali/consultar');
        expect(find.text('Minhas reservas'), findsWidgets);

        await _book(db, 16, 'Maria Souza');
        final code = (await db.collection('bookings').get()).docs.single.id;
        await app.go('/e/rali/reserva/$code');
        expect(find.text('Reserva confirmada.'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('no computador as abas ficam no topo', (tester) async {
      await pumpApp(tester, size: desktopSize);

      expect(find.text('Reservar'), findsOneWidget);
      expect(find.text('Minhas reservas'), findsOneWidget);
      await tester.tap(find.text('Minhas reservas'));
      await tester.pumpAndSettle();
      expect(find.text('Código da reserva'), findsOneWidget);
    });
  });

  group('proprietário no computador', () {
    testWidgets('menu lateral, agenda em grade e janela de bloqueio', (
      tester,
    ) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(
        tester,
        db: db,
        size: desktopSize,
        auth: FakeAuthRepository(signedIn: true),
      );
      await _book(db, 16, 'Ana Lima');
      await app.go('/admin');

      for (final item in ['Agenda', 'Reservas', 'Quadras', 'Sair']) {
        expect(find.text(item), findsWidgets);
      }
      // Uma coluna por quadra, com a reserva na linha das 16h.
      expect(find.text('Quadra Ouro'), findsOneWidget);
      expect(find.text('Quadra Itacolomi'), findsOneWidget);
      expect(find.text('Ana Lima'), findsOneWidget);
      expect(find.text('Próximas reservas'), findsOneWidget);
      expect(find.text('Ana Lima · Ouro'), findsOneWidget);

      await tester.ensureVisible(agendaHour('pedra-sabao', 18));
      await tester.pumpAndSettle();
      await tester.tap(agendaHour('pedra-sabao', 18));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.text('Bloquear 18h'), findsOneWidget);
      await tester.tap(find.text('Bloquear 1 hora'));
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsNothing);
      expect(
        (await venueCol(
          db,
          'blocks',
        ).doc('pedra-sabao_20261031_18').get()).exists,
        isTrue,
      );
      expect(find.text('Bloqueio'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('reservas e quadras em duas colunas', (tester) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(
        tester,
        db: db,
        size: desktopSize,
        auth: FakeAuthRepository(signedIn: true),
      );
      await _book(db, 16, 'Ana Lima');

      await app.go('/admin/reservas');
      final report = tester.getRect(find.byKey(const ValueKey('relatorio')));
      final row = tester.getRect(find.text('Ana Lima · Ouro'));
      expect(row.left, greaterThan(report.right));

      await app.go('/admin/quadras');
      expect(find.text('+ Cadastrar quadra'), findsOneWidget);
      expect(find.text('Meu espaço'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('login com a quadra ao lado do formulário', (tester) async {
      final app = await pumpApp(tester, size: desktopSize);

      await app.go('/admin/login');
      final field = tester.getRect(
        find.widgetWithText(TextFormField, 'E-mail'),
      );
      expect(field.left, greaterThan(desktopSize.width / 2));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('a agenda do proprietário cabe no tablet', (tester) async {
    final app = await pumpApp(
      tester,
      size: _tablet,
      auth: FakeAuthRepository(signedIn: true),
    );
    await app.go('/admin');

    expect(find.text('Próximas reservas'), findsOneWidget);
    expect(agendaHour('ouro', 18), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
