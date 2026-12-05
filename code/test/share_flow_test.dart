import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:tennis_booking/core/app_links.dart';
import 'package:tennis_booking/core/url_opener.dart';
import 'package:tennis_booking/features/booking/data/firestore_booking_repository.dart';
import 'package:tennis_booking/features/booking/domain/slot_ref.dart';
import 'package:tennis_booking/features/booking/presentation/widgets/ticket_card.dart';

import 'helpers/fake_auth_repository.dart';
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

/// Troca o abridor de links por um que só anota o que foi aberto.
({List<Uri> opened, Override override}) _recordingOpener({bool result = true}) {
  final opened = <Uri>[];
  final override = urlOpenerProvider.overrideWithValue((uri) async {
    opened.add(uri);
    return result;
  });
  return (opened: opened, override: override);
}

void main() {
  group('ingresso', () {
    testWidgets('mostra o QR Code que abre o ingresso da reserva', (
      tester,
    ) async {
      final db = FakeFirebaseFirestore();
      final semantics = tester.ensureSemantics();
      final app = await pumpApp(tester, db: db);
      final code = await _book(db, 16);

      await app.go('/e/rali/reserva/$code');

      expect(find.byType(QrImageView), findsOneWidget);
      expect(
        tester.widget<TicketQr>(find.byType(TicketQr)).link,
        AppLinks.ticket('rali', code),
      );
      expect(
        find.bySemanticsLabel('QR Code do ingresso $code'),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('o botão abre o WhatsApp com a confirmação pronta', (
      tester,
    ) async {
      final recorder = _recordingOpener();
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(tester, db: db, overrides: [recorder.override]);
      final code = await _book(db, 16);

      await app.go('/e/rali/reserva/$code');
      await scrollTo(tester, find.text('Enviar para o meu WhatsApp'));
      await tester.tap(find.text('Enviar para o meu WhatsApp'));
      await tester.pumpAndSettle();

      final uri = recorder.opened.single;
      expect(uri.host, 'wa.me');
      expect(uri.path, '/5531988123401');
      final text = uri.queryParameters['text']!;
      expect(text, contains('Olá, Maria!'));
      expect(text, contains('Quadra Ouro'));
      expect(text, contains(code));
      expect(text, contains(AppLinks.ticket('rali', code)));
    });

    testWidgets('duas reservas vão numa só mensagem', (tester) async {
      final recorder = _recordingOpener();
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(tester, db: db, overrides: [recorder.override]);
      final first = await _book(db, 16);
      final second = await _book(db, 17);

      await app.go('/e/rali/reserva/$first,$second');
      expect(find.byType(QrImageView), findsNWidgets(2));
      await scrollTo(tester, find.text('Enviar para o meu WhatsApp'));
      await tester.tap(find.text('Enviar para o meu WhatsApp'));
      await tester.pumpAndSettle();

      expect(recorder.opened, hasLength(1));
      final text = recorder.opened.single.queryParameters['text']!;
      expect(text, contains('Suas reservas'));
      expect(text, contains(first));
      expect(text, contains(second));
    });

    testWidgets('avisa quando o WhatsApp não abre', (tester) async {
      final recorder = _recordingOpener(result: false);
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(tester, db: db, overrides: [recorder.override]);
      final code = await _book(db, 16);

      await app.go('/e/rali/reserva/$code');
      await scrollTo(tester, find.text('Enviar para o meu WhatsApp'));
      await tester.tap(find.text('Enviar para o meu WhatsApp'));
      await tester.pumpAndSettle();

      expect(find.text('Não foi possível abrir o WhatsApp.'), findsOneWidget);
    });
  });

  group('minhas reservas', () {
    testWidgets('reserva ativa pode enviar o ingresso; cancelada não', (
      tester,
    ) async {
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(tester, db: db);
      final active = await _book(db, 16);
      final cancelled = await _book(db, 17);
      await FirestoreBookingRepository(
        db,
        venueId: 'rali',
        clock: () => testNow,
      ).cancelBooking(cancelled);

      await app.go('/e/rali/consultar?codigo=$active');
      expect(find.text('Enviar ingresso por WhatsApp'), findsOneWidget);

      await app.go('/e/rali/consultar?codigo=$cancelled');
      expect(find.text('Cancelada'), findsOneWidget);
      expect(find.text('Enviar ingresso por WhatsApp'), findsNothing);
    });
  });

  group('proprietário', () {
    testWidgets('avisa o cliente pelo WhatsApp a partir da reserva', (
      tester,
    ) async {
      final recorder = _recordingOpener();
      final db = FakeFirebaseFirestore();
      final app = await pumpApp(
        tester,
        db: db,
        auth: FakeAuthRepository(signedIn: true),
        overrides: [recorder.override],
      );
      final code = await _book(db, 16);

      await app.go('/admin/reservas');
      await scrollTo(tester, find.textContaining('Maria Souza'));
      await tester.tap(find.textContaining('Maria Souza'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enviar confirmação por WhatsApp'));
      await tester.pumpAndSettle();

      final uri = recorder.opened.single;
      expect(uri.path, '/5531988123401');
      expect(uri.queryParameters['text'], contains(code));
    });
  });
}
