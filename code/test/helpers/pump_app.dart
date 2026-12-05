import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tennis_booking/app/app.dart';
import 'package:tennis_booking/app/router/app_router.dart';
import 'package:tennis_booking/core/clock.dart';
import 'package:tennis_booking/features/admin/data/firestore_admin_repository.dart';
import 'package:tennis_booking/features/auth/data/auth_repository.dart';
import 'package:tennis_booking/features/booking/application/booking_providers.dart';

import 'fake_auth_repository.dart';

/// Sábado, 31/10/2026, 14h20: igual ao protótipo.
final testNow = DateTime(2026, 10, 31, 14, 20);

class TestApp {
  TestApp({required this.db, required this.auth, required this.tester});

  final FakeFirebaseFirestore db;
  final FakeAuthRepository auth;
  final WidgetTester tester;

  GoRouter get router {
    final container = ProviderScope.containerOf(
      tester.element(find.byType(TennisBookingApp)),
    );
    return container.read(appRouterProvider);
  }

  /// Vai para uma rota e espera as animações terminarem.
  Future<void> go(String location) async {
    router.go(location);
    await tester.pumpAndSettle();
  }
}

/// Coleção de um espaço (`venues/rali/<nome>`), onde ficam quadras, travas de
/// horário, bloqueios e contadores.
CollectionReference<Map<String, dynamic>> venueCol(
  FirebaseFirestore db,
  String name, {
  String venue = 'rali',
}) => db.collection('venues').doc(venue).collection(name);

/// Cria o espaço de testes (`rali`) com o endereço do protótipo.
Future<void> seedVenue(
  FirebaseFirestore db, {
  String id = 'rali',
  String name = 'Rali',
  String address = 'Rua do Bosque, 240 · Ouro Preto',
  bool published = true,
}) => db.collection('venues').doc(id).set({
  'name': name,
  'address': address,
  'ownerUid': 'dono',
  'published': published,
});

bool _fontsLoaded = false;

/// Por padrão os testes desenham tudo com a fonte Ahem (letras quadradas e
/// largas), o que gera overflows falsos. Carrega as fontes reais do app.
Future<void> loadAppFonts() async {
  if (_fontsLoaded) return;
  for (final (family, asset) in [
    ('Anybody', 'assets/fonts/anybody/Anybody-Variable.ttf'),
    ('HankenGrotesk', 'assets/fonts/hanken/HankenGrotesk-Variable.ttf'),
  ]) {
    final loader = FontLoader(family)..addFont(rootBundle.load(asset));
    await loader.load();
  }
  _fontsLoaded = true;
}

/// O cartão de uma quadra na tela de reserva (pelo título, "Quadra Ouro").
Finder courtCard(String title) => find.text(title);

/// Botão de um horário na tela de reserva do cliente.
Finder slotButton(String court, int hour) =>
    find.byKey(ValueKey('slot-$court-$hour'));

/// Uma hora de uma quadra na agenda do proprietário.
Finder agendaHour(String court, int hour) =>
    find.byKey(ValueKey('hora-$court-$hour'));

/// Tamanho de tela de um computador, para os testes do layout largo.
const desktopSize = Size(1440, 900);

/// Rola a lista até o widget aparecer.
Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

/// Abre o app numa tela de 390 x 844 (ou [size]), com banco e login falsos, o
/// relógio fixo e sem animações contínuas (para o `pumpAndSettle` terminar).
Future<TestApp> pumpApp(
  WidgetTester tester, {
  FakeAuthRepository? auth,
  FakeFirebaseFirestore? db,
  bool seedCourts = true,
  Size size = const Size(390, 844),
  List<Override> overrides = const [],
}) async {
  await loadAppFonts();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

  final fakeDb = db ?? FakeFirebaseFirestore();
  final fakeAuth = auth ?? FakeAuthRepository();
  await seedVenue(fakeDb);
  if (seedCourts) {
    await FirestoreAdminRepository(
      fakeDb,
      venueId: 'rali',
    ).ensureDefaultCourts();
  }

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(fakeAuth),
        firestoreProvider.overrideWithValue(fakeDb),
        clockProvider.overrideWithValue(() => testNow),
        ...overrides,
      ],
      child: const TennisBookingApp(),
    ),
  );
  await tester.pumpAndSettle();
  return TestApp(db: fakeDb, auth: fakeAuth, tester: tester);
}
