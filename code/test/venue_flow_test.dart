import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tennis_booking/features/booking/data/firestore_booking_repository.dart';
import 'package:tennis_booking/features/booking/domain/slot_ref.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/pump_app.dart';

final _today = DateTime(2026, 10, 31);

/// Banco com dois espaços: `rali` (Ouro, Pedra-sabão e Itacolomi, criadas pelo
/// `pumpApp`) e `arena-sol` (só a quadra Sol).
Future<FakeFirebaseFirestore> _twoVenues() async {
  final db = FakeFirebaseFirestore();
  await seedVenue(
    db,
    id: 'arena-sol',
    name: 'Arena Sol',
    address: 'Av. Central, 10',
  );
  await venueCol(db, 'courts', venue: 'arena-sol').doc('sol').set({
    'name': 'Sol',
    'surface': 'grama',
    'active': true,
    'order': 0,
  });
  return db;
}

Future<String> _bookAt(
  FakeFirebaseFirestore db, {
  required String venue,
  required String court,
  required int hour,
  String name = 'Maria Souza',
}) async {
  final booking =
      await FirestoreBookingRepository(
        db,
        venueId: venue,
        clock: () => testNow,
      ).createBooking(
        slot: SlotRef(courtId: court, date: _today, hour: hour),
        clientName: name,
        clientPhone: '31988123401',
      );
  return booking.code;
}

void main() {
  group('escolher o espaço', () {
    testWidgets('com vários espaços, o cliente escolhe onde jogar', (
      tester,
    ) async {
      final db = await _twoVenues();
      final app = await pumpApp(tester, db: db);

      // Com 2 espaços a abertura não pula a escolha.
      expect(find.text('Rali'), findsWidgets);
      expect(find.text('Arena Sol'), findsOneWidget);
      expect(courtCard('Quadra Ouro'), findsNothing);

      await tester.tap(find.text('Arena Sol'));
      await tester.pumpAndSettle();

      expect(find.text('Arena Sol'), findsOneWidget);
      expect(find.text('Av. Central, 10'), findsOneWidget);
      expect(courtCard('Quadra Sol'), findsOneWidget);
      expect(courtCard('Quadra Ouro'), findsNothing);
      expect(app.router.state.uri.path, '/e/arena-sol');
    });

    testWidgets('com um só espaço, segue direto para ele', (tester) async {
      final app = await pumpApp(tester);

      expect(app.router.state.uri.path, '/e/rali');
      expect(courtCard('Quadra Ouro'), findsOneWidget);
    });

    testWidgets('espaço que não existe avisa e leva à lista', (tester) async {
      final app = await pumpApp(tester, db: await _twoVenues());

      await app.go('/e/fantasma');

      expect(find.text('Não encontramos esse espaço.'), findsOneWidget);
      await tester.tap(find.text('Ver os espaços'));
      await tester.pumpAndSettle();
      expect(find.text('Arena Sol'), findsOneWidget);
    });

    testWidgets('uma reserva num espaço não cria trava em outro', (
      tester,
    ) async {
      final db = await _twoVenues();
      final app = await pumpApp(tester, db: db);
      await venueCol(db, 'courts', venue: 'arena-sol').doc('ouro').set({
        'name': 'Ouro',
        'surface': 'saibro',
        'active': true,
        'order': 1,
      });
      // 16h da quadra `ouro` ocupada só na Arena Sol.
      await _bookAt(db, venue: 'arena-sol', court: 'ouro', hour: 16);

      await app.go('/e/rali');
      expect(
        (await venueCol(db, 'slots').get()).docs,
        isEmpty,
        reason: 'a reserva da Arena Sol não cria trava no Rali',
      );
      expect(
        (await venueCol(db, 'slots', venue: 'arena-sol').get()).docs.length,
        1,
      );
    });
  });

  group('reservas por espaço', () {
    testWidgets('o código de um espaço não vale em outro', (tester) async {
      final db = await _twoVenues();
      final app = await pumpApp(tester, db: db);
      final code = await _bookAt(db, venue: 'rali', court: 'ouro', hour: 16);

      await app.go('/e/arena-sol/consultar');
      await tester.enterText(find.byType(TextField), code);
      await tester.tap(find.text('Consultar'));
      await tester.pumpAndSettle();
      expect(
        find.text('Não encontramos uma reserva com esse código.'),
        findsOneWidget,
      );

      await app.go('/e/rali/consultar');
      await tester.enterText(find.byType(TextField), code);
      await tester.tap(find.text('Consultar'));
      await tester.pumpAndSettle();
      expect(find.text('Reserva ativa'), findsOneWidget);
    });

    testWidgets('a reserva guarda o espaço e o ingresso mostra o nome', (
      tester,
    ) async {
      final db = await _twoVenues();
      final app = await pumpApp(tester, db: db);
      final code = await _bookAt(
        db,
        venue: 'arena-sol',
        court: 'sol',
        hour: 17,
      );

      final data = (await db.collection('bookings').doc(code).get()).data()!;
      expect(data['venueId'], 'arena-sol');
      expect(data['venueName'], 'Arena Sol');

      await app.go('/e/arena-sol/reserva/$code');
      expect(find.text('Arena Sol'), findsOneWidget);
    });
  });

  group('proprietários', () {
    testWidgets('cada proprietário vê só as quadras do seu espaço', (
      tester,
    ) async {
      final db = await _twoVenues();
      final app = await pumpApp(
        tester,
        db: db,
        auth: FakeAuthRepository(signedIn: true, venueId: 'arena-sol'),
      );

      await app.go('/admin/quadras');

      expect(find.text('Sol'), findsWidgets);
      expect(find.text('Ouro'), findsNothing);
      expect(find.text('Pedra-sabão'), findsNothing);
    });

    testWidgets('cada proprietário vê só as reservas do seu espaço', (
      tester,
    ) async {
      final db = await _twoVenues();
      final app = await pumpApp(
        tester,
        db: db,
        auth: FakeAuthRepository(signedIn: true, venueId: 'arena-sol'),
      );
      await _bookAt(
        db,
        venue: 'rali',
        court: 'ouro',
        hour: 16,
        name: 'Cliente Do Rali',
      );
      await _bookAt(
        db,
        venue: 'arena-sol',
        court: 'sol',
        hour: 17,
        name: 'Cliente Da Sol',
      );

      await app.go('/admin/reservas');

      expect(find.text('Cliente Da Sol · Sol'), findsOneWidget);
      expect(find.textContaining('Cliente Do Rali'), findsNothing);
    });

    testWidgets('o novo proprietário cria a conta e o espaço pelo cadastro', (
      tester,
    ) async {
      final auth = FakeAuthRepository();
      final app = await pumpApp(tester, auth: auth);

      await app.go('/admin/cadastro');
      expect(find.text('Criar meu espaço'), findsOneWidget);

      // Nome curto demais e senha fraca: não envia.
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nome do espaço'),
        'Ab',
      );
      await scrollTo(tester, find.text('Criar meu espaço'));
      await tester.tap(find.text('Criar meu espaço'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Informe o nome do espaço'), findsOneWidget);
      expect(auth.lastRegistration, isNull);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nome do espaço'),
        'Arena Nova',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Endereço (opcional)'),
        'Rua A, 10',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'E-mail'),
        'dona@arena.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Senha (mínimo 6 caracteres)'),
        'segredo1',
      );
      await scrollTo(tester, find.text('Criar meu espaço'));
      await tester.tap(find.text('Criar meu espaço'));
      await tester.pumpAndSettle();

      expect(auth.lastRegistration?.venueName, 'Arena Nova');
      expect(auth.lastRegistration?.address, 'Rua A, 10');
      // Depois do cadastro, o app entra no painel.
      expect(app.router.state.uri.path, '/admin');
    });

    testWidgets('quem não é proprietário não entra no painel', (tester) async {
      final app = await pumpApp(tester);

      await app.go('/admin/quadras');

      expect(find.text('Entrar'), findsOneWidget);
      expect(find.byType(TextFormField), findsNWidgets(2));
    });
  });

  group('publicar o espaço', () {
    testWidgets('o cliente só vê espaços publicados', (tester) async {
      final db = await _twoVenues();
      await seedVenue(db, id: 'rascunho', name: 'Rascunho', published: false);
      final app = await pumpApp(tester, db: db);

      expect(find.text('Arena Sol'), findsOneWidget);
      expect(find.text('Rascunho'), findsNothing);

      // E o link direto de um espaço não publicado não abre.
      await app.go('/e/rascunho');
      expect(find.text('Não encontramos esse espaço.'), findsOneWidget);
      expect(courtCard('Quadra Sol'), findsNothing);
    });

    testWidgets('o cadastro envia o e-mail de confirmação', (tester) async {
      final auth = FakeAuthRepository();
      final app = await pumpApp(tester, auth: auth);

      await app.go('/admin/cadastro');
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nome do espaço'),
        'Arena Nova',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'E-mail'),
        'dona@arena.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Senha (mínimo 6 caracteres)'),
        'segredo1',
      );
      await scrollTo(tester, find.text('Criar meu espaço'));
      await tester.tap(find.text('Criar meu espaço'));
      await tester.pumpAndSettle();

      expect(auth.verificationEmailsSent, 1);
    });

    testWidgets('o dono é avisado e só publica com o e-mail confirmado', (
      tester,
    ) async {
      final db = FakeFirebaseFirestore();
      final auth = FakeAuthRepository(signedIn: true);
      final app = await pumpApp(tester, db: db, auth: auth);
      await db.collection('venues').doc('rali').update({'published': false});
      await app.go('/admin');
      await tester.pumpAndSettle();

      // O painel avisa, e o aviso leva à aba Quadras.
      expect(find.byKey(const ValueKey('aviso-publicar')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('aviso-publicar')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('espaco-nao-publicado')),
        findsOneWidget,
      );

      // Sem confirmar o e-mail, não publica.
      await tester.tap(find.text('Publicar espaço'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ainda não encontramos'), findsOneWidget);
      expect(
        (await db.collection('venues').doc('rali').get())['published'],
        isFalse,
      );

      // Reenviar o e-mail.
      await tester.tap(find.text('Reenviar e-mail'));
      await tester.pumpAndSettle();
      expect(auth.verificationEmailsSent, 1);

      // Com o e-mail confirmado, publica.
      auth.emailVerified = true;
      await tester.tap(find.text('Publicar espaço'));
      await tester.pumpAndSettle();
      expect(
        (await db.collection('venues').doc('rali').get())['published'],
        isTrue,
      );
      expect(find.byKey(const ValueKey('espaco-nao-publicado')), findsNothing);
    });
  });
}
