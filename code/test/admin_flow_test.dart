import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tennis_booking/core/ui/sun_switch.dart';
import 'package:tennis_booking/core/url_opener.dart';
import 'package:tennis_booking/features/booking/data/firestore_booking_repository.dart';
import 'package:tennis_booking/features/booking/domain/slot_ref.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/pump_app.dart';

final _today = DateTime(2026, 10, 31);

Future<void> _book(
  FakeFirebaseFirestore db, {
  required int hour,
  required String name,
  required String phone,
  String court = 'ouro',
  DateTime? date,
}) async {
  await FirestoreBookingRepository(
    db,
    venueId: 'rali',
    clock: () => testNow,
  ).createBooking(
    slot: SlotRef(courtId: court, date: date ?? _today, hour: hour),
    clientName: name,
    clientPhone: phone,
  );
}

void main() {
  testWidgets('o painel mostra o resumo e quem reservou', (tester) async {
    final db = FakeFirebaseFirestore();
    final app = await pumpApp(
      tester,
      db: db,
      auth: FakeAuthRepository(signedIn: true),
    );
    await _book(db, hour: 16, name: 'Ana Lima', phone: '31988123401');
    await _book(db, hour: 17, name: 'Bruno Reis', phone: '31999990000');
    await app.go('/admin');

    // 3 quadras x 7 horas restantes (15h a 21h) = 21; 2 reservadas.
    expect(
      find.textContaining('Hoje, sáb 31', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('2'), findsWidgets);
    // 2 reservas em 3 quadras x 15 horas = 45 horários: 4%.
    expect(
      find.text('Hoje: 2 reservas · utilização das quadras 4%'),
      findsOneWidget,
    );
    await scrollTo(tester, find.text('Bruno Reis'));
    expect(find.text('Ana Lima'), findsWidgets);
    expect(find.text('Bruno Reis'), findsWidgets);
  });

  testWidgets('bloquear e desbloquear um horário livre', (tester) async {
    final db = FakeFirebaseFirestore();
    final app = await pumpApp(
      tester,
      db: db,
      auth: FakeAuthRepository(signedIn: true),
    );
    await app.go('/admin');

    await tester.ensureVisible(agendaHour('ouro', 18));
    await tester.pumpAndSettle();
    await tester.tap(agendaHour('ouro', 18));
    await tester.pumpAndSettle();
    expect(find.text('Bloquear 18h'), findsOneWidget);
    await tester.tap(find.text('2h'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Manutenção da rede');
    await tester.tap(find.text('Bloquear 2 horas'));
    await tester.pumpAndSettle();

    final blocks = await venueCol(db, 'blocks').get();
    expect(blocks.docs.map((d) => d.id).toSet(), {
      'ouro_20261031_18',
      'ouro_20261031_19',
    });
    // O motivo fica só numa anotação do proprietário, não no bloqueio público.
    expect(blocks.docs.first.data().containsKey('reason'), isFalse);
    final notes = await venueCol(db, 'blockNotes').get();
    expect(notes.docs.map((d) => d.data()['reason']).toSet(), {
      'Manutenção da rede',
    });
    await scrollTo(tester, find.text('Bloqueio').last);
    expect(find.text('Bloqueio'), findsNWidgets(2));

    await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
    await tester.pumpAndSettle();
    await tester.ensureVisible(agendaHour('ouro', 18));
    await tester.pumpAndSettle();
    await tester.tap(agendaHour('ouro', 18));
    await tester.pumpAndSettle();
    expect(find.text('Bloqueio das 18h'), findsOneWidget);
    await tester.tap(find.text('Desbloquear horário'));
    await tester.pumpAndSettle();

    expect((await venueCol(db, 'blocks').get()).docs.length, 1);
  });

  testWidgets('horário já reservado não pode ser bloqueado', (tester) async {
    final db = FakeFirebaseFirestore();
    final app = await pumpApp(
      tester,
      db: db,
      auth: FakeAuthRepository(signedIn: true),
    );
    await app.go('/admin');

    await tester.ensureVisible(agendaHour('ouro', 18));
    await tester.pumpAndSettle();
    await tester.tap(agendaHour('ouro', 18));
    await tester.pumpAndSettle();
    // Alguém reserva o horário depois de a folha abrir.
    await _book(db, hour: 18, name: 'Ana Lima', phone: '31988123401');
    await tester.tap(find.text('Bloquear 1 hora'));
    await tester.pumpAndSettle();

    expect(find.textContaining('já tem uma reserva'), findsOneWidget);
    expect((await venueCol(db, 'blocks').get()).docs, isEmpty);
  });

  testWidgets('lista de reservas filtra por busca, status e quadra', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    final app = await pumpApp(
      tester,
      db: db,
      auth: FakeAuthRepository(signedIn: true),
    );
    await _book(db, hour: 16, name: 'Ana Lima', phone: '31988123401');
    await _book(
      db,
      hour: 17,
      name: 'Bruno Reis',
      phone: '31999990000',
      court: 'itacolomi',
    );
    final repo = FirestoreBookingRepository(
      db,
      venueId: 'rali',
      clock: () => testNow,
    );
    final second = await repo.createBooking(
      slot: SlotRef(courtId: 'ouro', date: _today, hour: 19),
      clientName: 'Carla Dias',
      clientPhone: '31977776666',
    );
    await repo.cancelBooking(second.code);
    await app.go('/admin/reservas');

    expect(find.text('Ana Lima · Ouro'), findsOneWidget);
    expect(find.text('Bruno Reis · Itacolomi'), findsOneWidget);
    expect(find.text('Carla Dias · Ouro'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'bruno');
    await tester.pumpAndSettle();
    expect(find.text('Ana Lima · Ouro'), findsNothing);
    expect(find.text('Bruno Reis · Itacolomi'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('Canceladas'));
    await tester.pumpAndSettle();
    expect(find.text('Carla Dias · Ouro'), findsOneWidget);
    expect(find.text('Ana Lima · Ouro'), findsNothing);

    await tester.tap(find.text('Todas').first);
    await tester.tap(find.text('Itacolomi'));
    await tester.pumpAndSettle();
    expect(find.text('Bruno Reis · Itacolomi'), findsOneWidget);
    expect(find.text('Ana Lima · Ouro'), findsNothing);
  });

  testWidgets('desativar uma quadra a esconde do cliente', (tester) async {
    final db = FakeFirebaseFirestore();
    final app = await pumpApp(
      tester,
      db: db,
      auth: FakeAuthRepository(signedIn: true),
    );
    await app.go('/admin/quadras');

    await tester.tap(find.byType(SunSwitch).first);
    await tester.pumpAndSettle();

    expect(
      (await venueCol(db, 'courts').doc('ouro').get()).data()!['active'],
      false,
    );
    expect(find.textContaining('desativada'), findsOneWidget);

    await app.go('/e/rali');
    expect(courtCard('Quadra Ouro'), findsNothing);
    expect(courtCard('Quadra Pedra-sabão'), findsOneWidget);
  });

  testWidgets('cadastrar quadra nova e criar as quadras de exemplo', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    final app = await pumpApp(
      tester,
      db: db,
      auth: FakeAuthRepository(signedIn: true),
      seedCourts: false,
    );
    await app.go('/admin/quadras');

    expect(find.text('Nenhuma quadra cadastrada ainda.'), findsOneWidget);
    await tester.tap(find.text('Criar as 3 quadras de exemplo'));
    await tester.pumpAndSettle();
    expect((await venueCol(db, 'courts').get()).docs.length, 3);

    await tester.tap(find.text('+ Cadastrar quadra'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Pôr do Sol');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(
      (await venueCol(db, 'courts').doc('por-do-sol').get()).exists,
      isTrue,
    );
    expect(find.text('Pôr do Sol'), findsOneWidget);
  });

  testWidgets('relatório de um período escolhido identifica os clientes', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    final app = await pumpApp(
      tester,
      db: db,
      auth: FakeAuthRepository(signedIn: true),
    );
    // Uma locação em 25/10 (feita "no passado") e duas hoje, 31/10.
    await FirestoreBookingRepository(
      db,
      venueId: 'rali',
      clock: () => DateTime(2026, 10, 20),
    ).createBooking(
      slot: SlotRef(courtId: 'ouro', date: DateTime(2026, 10, 25), hour: 10),
      clientName: 'Diego Melo',
      clientPhone: '31955554444',
    );
    await _book(db, hour: 16, name: 'Ana Lima', phone: '31988123401');
    await _book(db, hour: 17, name: 'Ana Lima', phone: '31988123401');
    await app.go('/admin/reservas');

    // Sem período: tudo.
    expect(find.text('3 locações'), findsOneWidget);
    expect(find.text('2 clientes · 0 canceladas · Ouro 3'), findsOneWidget);

    // Período informado: de 24/10 a 26/10 (outubro é o primeiro mês do seletor).
    await tester.tap(find.text('Escolher período'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('24').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('26').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();

    expect(find.text('24/10 a 26/10'), findsOneWidget);
    expect(find.text('1 locação'), findsOneWidget);
    expect(find.text('Diego Melo · Ouro'), findsOneWidget);
    expect(find.text('Ana Lima · Ouro'), findsNothing);

    // A planilha copiada traz o cliente e o telefone.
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
    await scrollTo(tester, find.text('Copiar relatório'));
    await tester.tap(find.text('Copiar relatório'));
    await tester.pumpAndSettle();
    expect(
      copied,
      contains('25/10/2026;10:00–11:00;Ouro;Diego Melo;31955554444'),
    );
    expect(copied, isNot(contains('Ana Lima')));
  });

  testWidgets('editar o nome e o piso de uma quadra', (tester) async {
    final db = FakeFirebaseFirestore();
    final app = await pumpApp(
      tester,
      db: db,
      auth: FakeAuthRepository(signedIn: true),
    );
    await app.go('/admin/quadras');

    await tester.tap(find.byTooltip('Editar Quadra Ouro'));
    await tester.pumpAndSettle();
    expect(find.text('Editar quadra'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Ouro Velho');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    final doc = await venueCol(db, 'courts').doc('ouro').get();
    expect(doc.data()!['name'], 'Ouro Velho');
    expect(doc.data()!['surface'], 'saibro');
    expect(find.text('Ouro Velho'), findsOneWidget);
  });

  testWidgets('editar quadra recusa o nome de outra quadra', (tester) async {
    final db = FakeFirebaseFirestore();
    final app = await pumpApp(
      tester,
      db: db,
      auth: FakeAuthRepository(signedIn: true),
    );
    await app.go('/admin/quadras');

    await tester.tap(find.byTooltip('Editar Quadra Ouro'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'itacolomi');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(find.text('Já existe uma quadra com esse nome.'), findsOneWidget);
    final doc = await venueCol(db, 'courts').doc('ouro').get();
    expect(doc.data()!['name'], 'Ouro');
  });

  testWidgets('a utilização não conta horários bloqueados como capacidade', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    final app = await pumpApp(
      tester,
      db: db,
      auth: FakeAuthRepository(signedIn: true),
    );
    await _book(db, hour: 16, name: 'Ana Lima', phone: '31988123401');
    // 5 horários bloqueados: 45 - 5 = 40 abertos; 1 reservado = 3% (2,5 arredonda para 3).
    for (final h in [8, 9, 10, 11, 12]) {
      await venueCol(db, 'blocks')
          .doc('pedra-sabao_20261031_${h.toString().padLeft(2, '0')}')
          .set({'courtId': 'pedra-sabao', 'date': '2026-10-31', 'hour': h});
    }
    await app.go('/admin');

    expect(
      find.text('Hoje: 1 reserva · utilização das quadras 3%'),
      findsOneWidget,
    );
  });

  testWidgets('voltar ao período escolhido não abre o seletor de novo', (
    tester,
  ) async {
    final app = await pumpApp(tester, auth: FakeAuthRepository(signedIn: true));
    await app.go('/admin/reservas');

    await tester.tap(find.text('Escolher período'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('24').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('26').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Hoje'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('24/10 a 26/10'));
    await tester.pumpAndSettle();

    // Voltou ao período, sem abrir o seletor.
    expect(find.text('Aplicar'), findsNothing);
  });

  testWidgets('a ficha da reserva mostra cliente, telefone, código e status', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    final app = await pumpApp(
      tester,
      db: db,
      auth: FakeAuthRepository(signedIn: true),
    );
    await _book(db, hour: 16, name: 'Ana Lima', phone: '31988123401');
    await app.go('/admin');

    await tester.ensureVisible(agendaHour('ouro', 16));
    await tester.pumpAndSettle();
    await tester.tap(agendaHour('ouro', 16));
    await tester.pumpAndSettle();

    final code = (await db.collection('bookings').get()).docs.single.id;
    expect(find.text('16:00–17:00'), findsOneWidget);
    expect(find.text('Quadra Ouro · Sáb 31 out'), findsOneWidget);
    expect(find.text('(31) 98812-3401'), findsOneWidget);
    expect(find.text(code), findsWidgets);
    expect(find.text('Reserva ativa'), findsOneWidget);
  });

  testWidgets(
    'o proprietário cancela com o motivo e avisa o cliente pelo WhatsApp',
    (tester) async {
      final db = FakeFirebaseFirestore();
      final opened = <Uri>[];
      final app = await pumpApp(
        tester,
        db: db,
        auth: FakeAuthRepository(signedIn: true),
        overrides: [
          urlOpenerProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
        ],
      );
      await _book(db, hour: 16, name: 'Ana Lima', phone: '31988123401');
      await app.go('/admin');

      await tester.ensureVisible(agendaHour('ouro', 16));
      await tester.pumpAndSettle();
      await tester.tap(agendaHour('ouro', 16));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar reserva'));
      await tester.pumpAndSettle();

      expect(find.text('Cancelar a reserva de Ana Lima?'), findsOneWidget);
      Finder confirm() =>
          find.widgetWithText(FilledButton, 'Confirmar cancelamento');
      expect(
        tester.widget<FilledButton>(confirm()).onPressed,
        isNull,
        reason: 'sem motivo, não cancela',
      );

      await tester.enterText(
        find.byType(TextField),
        'Chuva forte: a quadra está alagada.',
      );
      await tester.pump();
      await tester.tap(confirm());
      await tester.pumpAndSettle();

      expect(find.text('Reserva cancelada.'), findsOneWidget);
      final booking = (await db.collection('bookings').get()).docs.single;
      expect(booking.data()['status'], 'cancelled');
      final slots = await db.collection('venues/rali/slots').get();
      expect(slots.docs, isEmpty, reason: 'o horário volta a ficar livre');

      await tester.tap(find.text('Enviar o motivo pelo WhatsApp'));
      await tester.pumpAndSettle();

      expect(opened, hasLength(1));
      expect(opened.single.path, '/5531988123401');
      final text = opened.single.queryParameters['text']!;
      expect(text, contains('Olá, Ana!'));
      expect(text, contains('foi cancelada pelo espaço'));
      expect(text, contains('Motivo: Chuva forte: a quadra está alagada.'));
      expect(text, contains(booking.id));
    },
  );

  testWidgets('voltar da tela de cancelamento mantém a reserva ativa', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    final app = await pumpApp(
      tester,
      db: db,
      auth: FakeAuthRepository(signedIn: true),
    );
    await _book(db, hour: 16, name: 'Ana Lima', phone: '31988123401');
    await app.go('/admin');

    await tester.ensureVisible(agendaHour('ouro', 16));
    await tester.pumpAndSettle();
    await tester.tap(agendaHour('ouro', 16));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar reserva'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voltar'));
    await tester.pumpAndSettle();

    expect(find.text('Reserva ativa'), findsOneWidget);
    final booking = (await db.collection('bookings').get()).docs.single;
    expect(booking.data()['status'], 'active');
  });
}
