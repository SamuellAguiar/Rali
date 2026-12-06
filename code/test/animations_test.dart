import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tennis_booking/app/theme/rali_motion.dart';
import 'package:tennis_booking/core/ui/sun.dart';
import 'package:tennis_booking/features/booking/data/firestore_booking_repository.dart';
import 'package:tennis_booking/features/booking/domain/slot_ref.dart';
import 'package:tennis_booking/features/booking/presentation/widgets/intro_overlay.dart';

import 'helpers/pump_app.dart';

final _today = DateTime(2026, 10, 31);

Future<String> _book(FakeFirebaseFirestore db, int hour) async {
  final booking =
      await FirestoreBookingRepository(
        db,
        venueId: 'rali',
        clock: () => testNow,
      ).createBooking(
        slot: SlotRef(courtId: 'ouro', date: _today, hour: hour),
        clientName: 'Maria Souza',
        clientPhone: '31988123401',
      );
  return booking.code;
}

Future<void> _openLookup(WidgetTester tester, TestApp app, String code) async {
  await app.go('/e/rali/consultar');
  await tester.enterText(find.byType(TextField), code);
  await tester.tap(find.text('Consultar'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Cancelar reserva'));
  await tester.pumpAndSettle();
}

void main() {
  group('cartaz da quadra', () {
    testWidgets('a hora escolhida aparece com a luz do horário', (
      tester,
    ) async {
      final app = await pumpApp(tester);
      await app.go('/e/rali');
      expect(find.byKey(const ValueKey('numeral-ouro')), findsNothing);

      await tester.ensureVisible(slotButton('ouro', 16));
      await tester.tap(slotButton('ouro', 16));
      await tester.pumpAndSettle();
      expect(find.text('16:00'), findsOneWidget);
      expect(find.text('com luz natural'), findsOneWidget);

      // Depois das 18h a quadra usa os refletores.
      await tester.tap(slotButton('ouro', 16));
      await tester.tap(slotButton('ouro', 19));
      await tester.pumpAndSettle();
      expect(find.text('19:00'), findsOneWidget);
      expect(find.text('com refletores'), findsOneWidget);
    });

    test('o numeral estica quando a sombra fica comprida', () {
      expect(Sun(8).numeralWidth, greaterThan(Sun(12.5).numeralWidth));
      expect(Sun(17).numeralWidth, greaterThan(Sun(13).numeralWidth));
    });
  });

  group('carimbos', () {
    testWidgets('o ingresso canta "Dentro."', (tester) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(tester, db: db);
      final code = await _book(db, 16);

      await app.go('/e/rali/reserva/$code');

      expect(find.text('Dentro.'), findsOneWidget);
      expect(find.text('Reserva confirmada.'), findsOneWidget);
    });
  });

  group('rodo', () {
    testWidgets('um toque sem arrastar não cancela', (tester) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(tester, db: db);
      final code = await _book(db, 16);
      await _openLookup(tester, app, code);

      await tester.tap(find.byKey(const ValueKey('rodo-cabo')));
      await tester.pumpAndSettle();

      expect(find.text('Cancelar a reserva?'), findsOneWidget);
      final booking = await db.collection('bookings').doc(code).get();
      expect(booking.data()!['status'], 'active');
    });

    testWidgets('soltar antes do fim não cancela', (tester) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(tester, db: db);
      final code = await _book(db, 16);
      await _openLookup(tester, app, code);

      await tester.drag(
        find.byKey(const ValueKey('rodo-cabo')),
        const Offset(60, 0),
      );
      await tester.pumpAndSettle();

      expect(find.text('Cancelar a reserva?'), findsOneWidget);
      final booking = await db.collection('bookings').doc(code).get();
      expect(booking.data()!['status'], 'active');
    });

    testWidgets('passar o rodo até o fim cancela e mostra "Fora."', (
      tester,
    ) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(tester, db: db);
      final code = await _book(db, 16);
      await _openLookup(tester, app, code);

      await tester.drag(
        find.byKey(const ValueKey('rodo-cabo')),
        const Offset(600, 0),
      );
      await tester.pumpAndSettle();

      expect(find.text('Fora.'), findsOneWidget);
      expect(find.text('Cancelada'), findsOneWidget);
      final booking = await db.collection('bookings').doc(code).get();
      expect(booking.data()!['status'], 'cancelled');
    });
  });

  group('desempenho', () {
    testWidgets('só o desenho da quadra anima, numa camada própria', (
      tester,
    ) async {
      final app = await pumpApp(tester);
      await app.go('/e/rali');

      final ouro = find.ancestor(
        of: find.text('Quadra Ouro'),
        matching: find.byType(Stack),
      );
      final sun = find.descendant(
        of: ouro.first,
        matching: find.byType(SunSweep),
      );
      expect(sun, findsOneWidget);
      // Os textos do cartão e os horários ficam fora do sol, que roda a cada
      // quadro.
      expect(
        find.descendant(of: sun, matching: find.text('Quadra Ouro')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: sun,
          matching: find.byKey(const ValueKey('slot-ouro-16')),
        ),
        findsNothing,
      );
      // E o sol tem uma camada de pintura só dele, sem o resto do cartão.
      final camadas = find.ancestor(
        of: sun,
        matching: find.byType(RepaintBoundary),
      );
      final soDoSol = camadas.evaluate().where(
        (e) => find
            .descendant(
              of: find.byElementPredicate((x) => x == e),
              matching: find.text('Quadra Ouro'),
            )
            .evaluate()
            .isEmpty,
      );
      expect(soDoSol, isNotEmpty);
    });

    Widget sunApp({required bool running}) => MaterialApp(
      home: SunSweep(
        running: running,
        restHour: 15,
        builder: (context, hour) => Text(hour.toStringAsFixed(2)),
      ),
    );

    testWidgets('o sol anda uma vez até a hora de descanso e para', (
      tester,
    ) async {
      await tester.pumpWidget(sunApp(running: true));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isTrue);

      await tester.pump(RaliMotion.sunSweep);
      await tester.pump();
      expect(find.text('15.00'), findsOneWidget);
      expect(
        tester.binding.hasScheduledFrame,
        isFalse,
        reason: 'parado, o app não redesenha a tela à toa',
      );
    });

    testWidgets('pausado, o sol para de pedir quadros', (tester) async {
      await tester.pumpWidget(sunApp(running: false));
      await tester.pump();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });
  });

  group('abertura', () {
    test('só ao abrir na escolha do espaço ou na página de um espaço', () {
      expect(IntroGate.opensWithIntro('/'), isTrue);
      expect(IntroGate.opensWithIntro('/e/arena-ouro-preto'), isTrue);
      expect(IntroGate.opensWithIntro('/e/arena-ouro-preto/'), isTrue);
      expect(
        IntroGate.opensWithIntro('/e/arena-ouro-preto/reserva/TN-AAAA'),
        isFalse,
      );
      expect(
        IntroGate.opensWithIntro('/e/arena-ouro-preto/consultar'),
        isFalse,
      );
      expect(IntroGate.opensWithIntro('/admin'), isFalse);
    });

    Widget gate(String path) => MaterialApp(
      home: IntroGate(initialPath: path, child: const Text('app')),
    );

    testWidgets('aparece e some sozinha', (tester) async {
      await tester.pumpWidget(gate('/'));
      expect(find.text('Escolha a hora pela sombra.'), findsOneWidget);

      // Some sozinha quando a animação termina.
      await tester.pumpAndSettle();
      expect(find.text('Escolha a hora pela sombra.'), findsNothing);
      expect(find.text('app'), findsOneWidget);
    });

    testWidgets('um toque pula a abertura', (tester) async {
      await tester.pumpWidget(gate('/'));
      await tester.tap(find.text('Toque para entrar'));
      await tester.pump();
      expect(find.text('Escolha a hora pela sombra.'), findsNothing);
    });

    testWidgets('não aparece ao abrir um ingresso', (tester) async {
      await tester.pumpWidget(gate('/e/rali/reserva/TN-AAAA'));
      expect(find.text('Escolha a hora pela sombra.'), findsNothing);
    });

    testWidgets('não aparece com "reduzir movimento"', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpWidget(gate('/'));
      expect(find.text('Escolha a hora pela sombra.'), findsNothing);
    });
  });
}
