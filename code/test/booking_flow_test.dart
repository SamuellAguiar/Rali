import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tennis_booking/features/booking/data/firestore_booking_repository.dart';
import 'package:tennis_booking/features/booking/domain/slot_ref.dart';

import 'helpers/pump_app.dart';

final _today = DateTime(2026, 10, 31);

SlotRef _slot(int hour, {String court = 'ouro', DateTime? date}) =>
    SlotRef(courtId: court, date: date ?? _today, hour: hour);

Future<void> _pick(WidgetTester tester, String court, int hour) async {
  await tester.ensureVisible(slotButton(court, hour));
  await tester.pumpAndSettle();
  await tester.tap(slotButton(court, hour));
  await tester.pumpAndSettle();
}

Future<void> _continue(WidgetTester tester) async {
  await tester.tap(find.text('Continuar'));
  await tester.pumpAndSettle();
}

Future<void> _fillClient(WidgetTester tester) async {
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Nome completo'),
    'Maria Souza',
  );
  await tester.enterText(
    find.widgetWithText(TextFormField, 'Telefone'),
    '31988123401',
  );
}

Future<void> _confirm(WidgetTester tester) async {
  final button = find.textContaining('Confirmar');
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  group('reservar no celular', () {
    testWidgets('tocar no horário, preencher os dados e receber o ingresso', (
      tester,
    ) async {
      final app = await pumpApp(tester);

      expect(courtCard('Quadra Ouro'), findsOneWidget);
      // Agora são 14h20: a grade de hoje começa às 15h.
      expect(slotButton('ouro', 14), findsNothing);
      expect(slotButton('ouro', 15), findsOneWidget);

      await _pick(tester, 'ouro', 16);
      expect(find.text('1 horário escolhido'), findsOneWidget);
      await _continue(tester);

      expect(find.text('Sua reserva'), findsOneWidget);
      expect(find.text('Sáb 31 out · 16:00–17:00'), findsOneWidget);
      await _fillClient(tester);
      await _confirm(tester);

      expect(find.text('Reserva confirmada.'), findsOneWidget);
      final bookings = await app.db.collection('bookings').get();
      expect(bookings.docs.length, 1);
      final data = bookings.docs.single.data();
      expect(data['clientName'], 'Maria Souza');
      expect(data['clientPhone'], '31988123401');
      expect(data['hour'], 16);
      expect(find.text(bookings.docs.single.id), findsOneWidget);
      expect(
        (await venueCol(app.db, 'slots').doc('ouro_20261031_16').get()).exists,
        isTrue,
      );
    });

    testWidgets('escolhe outro dia e reserva dois horários de uma vez', (
      tester,
    ) async {
      final app = await pumpApp(tester);

      await tester.tap(find.byKey(const ValueKey('dia-2026-11-01')));
      await tester.pumpAndSettle();
      // Amanhã a grade começa às 7h.
      await _pick(tester, 'ouro', 7);
      await _pick(tester, 'pedra-sabao', 8);
      expect(find.text('2 horários escolhidos'), findsOneWidget);
      await _continue(tester);
      await _fillClient(tester);
      await _confirm(tester);

      expect(find.text('Reservas confirmadas.'), findsOneWidget);
      final hours = (await app.db.collection('bookings').get()).docs
          .map((d) => '${d['courtId']} ${d['date']} ${d['hour']}')
          .toSet();
      expect(hours, {'ouro 2026-11-01 7', 'pedra-sabao 2026-11-01 8'});
    });

    testWidgets('não passa de 2 horários no mesmo dia', (tester) async {
      await pumpApp(tester);

      for (final h in [15, 16, 17]) {
        await _pick(tester, 'ouro', h);
      }

      expect(find.text('2 horários escolhidos'), findsOneWidget);
      expect(find.textContaining('Você já escolheu 2'), findsOneWidget);
    });

    testWidgets('horário ocupado não pode ser escolhido', (tester) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(tester, db: db);
      await FirestoreBookingRepository(
        db,
        venueId: 'rali',
        clock: () => testNow,
      ).createBooking(
        slot: _slot(16),
        clientName: 'João Pereira',
        clientPhone: '31999990000',
      );
      await app.go('/e/rali');

      expect(
        find.bySemanticsLabel('Quadra Ouro, 16:00–17:00, ocupado'),
        findsOneWidget,
      );
      await _pick(tester, 'ouro', 16);
      expect(find.text('1 horário escolhido'), findsNothing);
      expect(find.text('Continuar'), findsNothing);
    });

    testWidgets('dados inválidos mostram os avisos e não reservam', (
      tester,
    ) async {
      final app = await pumpApp(tester);

      await _pick(tester, 'ouro', 16);
      await _continue(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nome completo'),
        'Maria',
      );
      await _confirm(tester);

      expect(find.text('Informe seu nome completo.'), findsOneWidget);
      expect(find.text('Informe um telefone com DDD.'), findsOneWidget);
      expect((await app.db.collection('bookings').get()).docs, isEmpty);
    });

    testWidgets('se o horário foi tomado enquanto preenchia, avisa', (
      tester,
    ) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(tester, db: db);

      await _pick(tester, 'ouro', 16);
      await _continue(tester);
      await _fillClient(tester);

      // Outra pessoa reserva o mesmo horário nesse meio-tempo.
      await FirestoreBookingRepository(
        db,
        venueId: 'rali',
        clock: () => testNow,
      ).createBooking(
        slot: _slot(16),
        clientName: 'João Pereira',
        clientPhone: '31999990000',
      );
      await _confirm(tester);

      expect(
        find.text('Esse horário não está mais disponível.'),
        findsOneWidget,
      );
      expect(find.textContaining('Toque nos horários livres'), findsWidgets);
      expect((await app.db.collection('bookings').get()).docs.length, 1);
    });
  });

  group('reservar no computador', () {
    testWidgets('o formulário fica ao lado da grade, sem passo extra', (
      tester,
    ) async {
      final app = await pumpApp(tester, size: desktopSize);

      expect(find.text('Sua reserva'), findsOneWidget);
      expect(find.text('Sou o proprietário'), findsOneWidget);
      expect(find.text('Continuar'), findsNothing);

      await _pick(tester, 'itacolomi', 18);
      expect(find.text('Quadra Itacolomi'), findsNWidgets(2));
      await _fillClient(tester);
      await _confirm(tester);

      expect(find.text('Reserva confirmada.'), findsOneWidget);
      final data = (await app.db.collection('bookings').get()).docs.single
          .data();
      expect(data['courtId'], 'itacolomi');
      expect(data['hour'], 18);
    });
  });

  group('minhas reservas', () {
    Future<String> bookFor(FakeFirebaseFirestore db, int hour) async {
      final booking =
          await FirestoreBookingRepository(
            db,
            venueId: 'rali',
            clock: () => testNow,
          ).createBooking(
            slot: _slot(hour),
            clientName: 'Maria Souza',
            clientPhone: '31988123401',
          );
      return booking.code;
    }

    testWidgets('consulta pelo código e cancela com confirmação', (
      tester,
    ) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(tester, db: db);
      final code = await bookFor(db, 16);

      await app.go('/e/rali/consultar');
      await tester.enterText(find.byType(TextField), code.toLowerCase());
      await tester.tap(find.text('Consultar'));
      await tester.pumpAndSettle();

      expect(find.text('Reserva ativa'), findsOneWidget);
      expect(find.text('Quadra Ouro'), findsOneWidget);

      // Voltar no diálogo não cancela.
      await tester.tap(find.text('Cancelar reserva'));
      await tester.pumpAndSettle();
      expect(find.text('Cancelar a reserva?'), findsOneWidget);
      await tester.tap(find.text('Voltar'));
      await tester.pumpAndSettle();
      expect(find.text('Reserva ativa'), findsOneWidget);

      await tester.tap(find.text('Cancelar reserva'));
      await tester.pumpAndSettle();
      // Confirma passando o rodo pela trilha inteira.
      await tester.drag(
        find.byKey(const ValueKey('rodo-cabo')),
        const Offset(600, 0),
      );
      await tester.pumpAndSettle();

      expect(find.text('Cancelada'), findsOneWidget);
      expect(find.text('Fora.'), findsOneWidget);
      expect(find.text('Cancelar reserva'), findsNothing);
      expect(
        (await venueCol(db, 'slots').doc('ouro_20261031_16').get()).exists,
        isFalse,
      );
    });

    testWidgets('o ingresso leva para a consulta com o código preenchido', (
      tester,
    ) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(tester, db: db);
      final code = await bookFor(db, 16);

      await app.go('/e/rali/reserva/$code');
      await scrollTo(tester, find.text('Ver em minhas reservas'));
      await tester.tap(find.text('Ver em minhas reservas'));
      await tester.pumpAndSettle();

      expect(find.text('Reserva ativa'), findsOneWidget);
    });

    testWidgets('código inexistente ou malformado mostra o aviso', (
      tester,
    ) async {
      final app = await pumpApp(tester);

      await app.go('/e/rali/consultar');
      await tester.enterText(find.byType(TextField), 'TN-ZZZZ-ZZZZ-ZZZZ-ZZZZ');
      await tester.tap(find.text('Consultar'));
      await tester.pumpAndSettle();
      expect(
        find.text('Não encontramos uma reserva com esse código.'),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField), 'lixo');
      await tester.tap(find.text('Consultar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('não parece certo'), findsOneWidget);
    });
  });
}
