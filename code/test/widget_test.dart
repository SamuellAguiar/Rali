import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_auth_repository.dart';
import 'helpers/pump_app.dart';

void main() {
  testWidgets('a rota pública abre sem autenticação', (tester) async {
    await pumpApp(tester);

    expect(find.text('Escolha o dia e o horário.'), findsOneWidget);
    expect(courtCard('Quadra Ouro'), findsOneWidget);
  });

  testWidgets('visitante é redirecionado do painel para o login', (
    tester,
  ) async {
    final app = await pumpApp(tester);

    await app.go('/admin');

    expect(find.text('Entrar'), findsOneWidget);
    expect(find.text('Sair'), findsNothing);
  });

  testWidgets('login válido leva ao painel e sair volta ao login', (
    tester,
  ) async {
    await pumpApp(tester);

    await scrollTo(tester, find.text('Sou o proprietário'));
    await tester.tap(find.text('Sou o proprietário'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'E-mail'),
      'a@b.c',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Senha'),
      'correta',
    );
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Hoje, sáb 31'), findsOneWidget);

    await tester.tap(find.text('Sair'));
    await tester.pumpAndSettle();

    expect(find.text('Entrar'), findsOneWidget);
  });

  testWidgets('senha inválida exibe a mensagem de erro', (tester) async {
    await pumpApp(tester, auth: FakeAuthRepository());

    await scrollTo(tester, find.text('Sou o proprietário'));
    await tester.tap(find.text('Sou o proprietário'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'E-mail'),
      'a@b.c',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Senha'),
      'errada',
    );
    await tester.tap(find.text('Entrar'));
    await tester.pumpAndSettle();

    expect(find.text('E-mail ou senha inválidos.'), findsOneWidget);
  });

  testWidgets('o endereço antigo da abertura leva para as reservas', (
    tester,
  ) async {
    final app = await pumpApp(tester);

    await app.go('/abertura');

    expect(app.router.state.uri.path, '/e/rali');
    expect(find.text('Escolha o dia e o horário.'), findsOneWidget);
  });

  testWidgets('"Esqueci a senha" pede o e-mail e envia o link', (tester) async {
    final auth = FakeAuthRepository();
    final app = await pumpApp(tester, auth: auth);
    await app.go('/admin/login');

    // Sem e-mail, só orienta.
    await tester.tap(find.text('Esqueci a senha'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Digite o seu e-mail'), findsOneWidget);
    expect(auth.passwordResets, isEmpty);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'E-mail'),
      'dono@arena.com',
    );
    await tester.tap(find.text('Esqueci a senha'));
    await tester.pumpAndSettle();

    expect(auth.passwordResets, ['dono@arena.com']);
    expect(find.textContaining('Se houver uma conta'), findsOneWidget);
  });
}
