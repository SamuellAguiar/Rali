import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tennis_booking/features/booking/data/firestore_booking_repository.dart';
import 'package:tennis_booking/features/booking/domain/slot_ref.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/pump_app.dart';

/// "Hoje" nos testes é sábado, 31/10/2026, 14h20.
final _today = DateTime(2026, 10, 31);

FirestoreBookingRepository _repo(FakeFirebaseFirestore db) =>
    FirestoreBookingRepository(db, venueId: 'rali', clock: () => testNow);

Future<String> _book(
  FakeFirebaseFirestore db, {
  required String name,
  required String phone,
  required int hour,
  DateTime? date,
  String court = 'ouro',
}) async {
  final booking = await _repo(db).createBooking(
    slot: SlotRef(courtId: court, date: date ?? _today, hour: hour),
    clientName: name,
    clientPhone: phone,
  );
  return booking.code;
}

/// Reservas em vários dias: hoje (2, uma cancelada), amanhã (1) e um dia
/// passado (1; criado com o relógio de antes).
Future<void> _seed(FakeFirebaseFirestore db) async {
  await _book(db, name: 'Ana Lima', phone: '31988123401', hour: 16);
  final cancelled = await _book(
    db,
    name: 'Carla Dias',
    phone: '31977776666',
    hour: 18,
  );
  await _repo(db).cancelBooking(cancelled);
  await _book(
    db,
    name: 'Bruno Reis',
    phone: '31999990000',
    hour: 9,
    date: DateTime(2026, 11, 1),
  );
  await FirestoreBookingRepository(
    db,
    venueId: 'rali',
    clock: () => DateTime(2026, 10, 20),
  ).createBooking(
    slot: SlotRef(courtId: 'ouro', date: DateTime(2026, 10, 25), hour: 10),
    clientName: 'Diego Melo',
    clientPhone: '31955554444',
  );
}

void main() {
  group('lista de reservas', () {
    testWidgets('agrupa por dia: hoje e próximos primeiro, depois anteriores', (
      tester,
    ) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(
        tester,
        db: db,
        auth: FakeAuthRepository(signedIn: true),
      );
      await _seed(db);
      await app.go('/admin/reservas');

      expect(find.text('Hoje · Sáb 31 out'), findsOneWidget);
      expect(find.text('Amanhã · Dom 1 nov'), findsOneWidget);
      expect(find.text('Anteriores'), findsOneWidget);
      expect(find.text('Dom 25 out'), findsOneWidget);

      // Ordem na tela: hoje, amanhã, "Anteriores", dia passado.
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('Hoje · Sáb 31 out'), lessThan(top('Amanhã · Dom 1 nov')));
      expect(top('Amanhã · Dom 1 nov'), lessThan(top('Anteriores')));
      expect(top('Anteriores'), lessThan(top('Dom 25 out')));
    });

    testWidgets('o cabeçalho do dia conta só as reservas ativas', (
      tester,
    ) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(
        tester,
        db: db,
        auth: FakeAuthRepository(signedIn: true),
      );
      await _seed(db);
      await app.go('/admin/reservas');

      // Hoje tem 2 reservas, uma cancelada: conta 1.
      expect(find.text('1 reserva'), findsWidgets);
    });

    testWidgets('a cancelada fica marcada e o horário aparece à esquerda', (
      tester,
    ) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(
        tester,
        db: db,
        auth: FakeAuthRepository(signedIn: true),
      );
      await _seed(db);
      await app.go('/admin/reservas');

      expect(find.text('Cancelada'), findsOneWidget);
      expect(find.text('16h'), findsOneWidget);
      expect(find.text('Ana Lima · Ouro'), findsOneWidget);
      final struck = tester.widget<Text>(find.text('Carla Dias · Ouro'));
      expect(struck.style?.decoration, TextDecoration.lineThrough);
    });

    testWidgets('sem reservas, ensina o que fazer e copia o link do espaço', (
      tester,
    ) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final app = await pumpApp(
        tester,
        auth: FakeAuthRepository(signedIn: true),
      );
      await app.go('/admin/reservas');

      expect(find.text('Ainda não há reservas.'), findsOneWidget);
      await tester.tap(find.text('Copiar link do espaço'));
      await tester.pumpAndSettle();

      expect(copied, endsWith('/e/rali'));
      expect(find.textContaining('Link copiado'), findsOneWidget);
    });

    testWidgets('filtro sem resultado oferece limpar os filtros', (
      tester,
    ) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(
        tester,
        db: db,
        auth: FakeAuthRepository(signedIn: true),
      );
      await _seed(db);
      await app.go('/admin/reservas');

      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.pumpAndSettle();
      expect(find.text('Nenhuma reserva com esses filtros.'), findsOneWidget);

      await tester.tap(find.text('Limpar filtros'));
      await tester.pumpAndSettle();
      expect(find.text('Nenhuma reserva com esses filtros.'), findsNothing);
      expect(find.text('Ana Lima · Ouro'), findsOneWidget);
      // E a busca é esvaziada junto.
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        isEmpty,
      );
    });
  });

  group('painel do dia', () {
    testWidgets('a faixa de dias mostra quantas reservas cada dia tem', (
      tester,
    ) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(
        tester,
        db: db,
        auth: FakeAuthRepository(signedIn: true),
      );
      await _seed(db);
      await app.go('/admin');

      final today = find.byKey(const ValueKey('dia-2026-10-31'));
      final tomorrow = find.byKey(const ValueKey('dia-2026-11-01'));
      expect(
        find.descendant(of: today, matching: find.text('1')),
        findsWidgets,
        reason: 'hoje tem 1 reserva ativa (a outra foi cancelada)',
      );
      expect(
        find.descendant(of: tomorrow, matching: find.text('1')),
        findsWidgets,
      );
      // 7 dias à frente, contando hoje.
      expect(find.byKey(const ValueKey('dia-2026-11-06')), findsOneWidget);
      expect(find.byKey(const ValueKey('dia-2026-11-07')), findsNothing);
    });

    testWidgets('escolher outro dia mostra as reservas daquele dia', (
      tester,
    ) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(
        tester,
        db: db,
        auth: FakeAuthRepository(signedIn: true),
      );
      await _seed(db);
      await app.go('/admin');
      expect(find.textContaining('Hoje, sáb 31'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('dia-2026-11-01')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Amanhã, dom 1'), findsOneWidget);
      expect(
        find.text('Dia: 1 reserva · utilização das quadras 2%'),
        findsOneWidget,
      );
      await scrollTo(tester, find.text('Bruno Reis').last);
      expect(find.text('Bruno Reis'), findsWidgets);
      expect(find.text('Ana Lima'), findsNothing);

      // Voltar a hoje.
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('dia-2026-10-31')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Hoje, sáb 31'), findsOneWidget);
    });
  });

  group('meu espaço', () {
    testWidgets('o proprietário edita o nome e o endereço do espaço', (
      tester,
    ) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(
        tester,
        db: db,
        auth: FakeAuthRepository(signedIn: true),
      );
      await app.go('/admin/quadras');

      expect(find.byKey(const ValueKey('meu-espaco')), findsOneWidget);
      expect(find.textContaining('/e/rali'), findsOneWidget);

      await tester.tap(find.text('Editar espaço'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nome do espaço'),
        'Rali Arena',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Endereço'),
        'Rua B, 20',
      );
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();

      final doc = await db.collection('venues').doc('rali').get();
      expect(doc.data()!['name'], 'Rali Arena');
      expect(doc.data()!['address'], 'Rua B, 20');
      expect(find.text('Rali Arena'), findsOneWidget);
    });

    testWidgets('nome curto demais não salva', (tester) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(
        tester,
        db: db,
        auth: FakeAuthRepository(signedIn: true),
      );
      await app.go('/admin/quadras');

      await tester.tap(find.text('Editar espaço'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nome do espaço'),
        'Ab',
      );
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Informe o nome do espaço'), findsOneWidget);
      expect((await db.collection('venues').doc('rali').get())['name'], 'Rali');
    });
  });
}
