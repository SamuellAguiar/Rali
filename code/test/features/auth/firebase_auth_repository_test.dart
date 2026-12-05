import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tennis_booking/features/auth/data/auth_repository.dart';

class _Auth extends Mock implements FirebaseAuth {}

class _User extends Mock implements User {}

class _Credential extends Mock implements UserCredential {}

void main() {
  late _Auth auth;
  late _User user;
  late _Credential credential;
  late FakeFirebaseFirestore db;
  late FirebaseAuthRepository repo;

  const email = 'dono@arena.com';
  const password = 'segredo1';

  void signInReturns() => when(
    () => auth.signInWithEmailAndPassword(email: email, password: password),
  ).thenAnswer((_) async => credential);

  setUp(() {
    auth = _Auth();
    user = _User();
    credential = _Credential();
    db = FakeFirebaseFirestore();
    repo = FirebaseAuthRepository(auth, db);

    when(() => user.uid).thenReturn('uid-1');
    when(() => credential.user).thenReturn(user);
    when(() => auth.currentUser).thenReturn(user);
    when(() => auth.signOut()).thenAnswer((_) async {});
    when(() => user.sendEmailVerification()).thenAnswer((_) async {});
    when(() => user.delete()).thenAnswer((_) async {});
  });

  group('entrar', () {
    test('o dono de um espaço entra', () async {
      await db.collection('admins').doc('uid-1').set({'venueId': 'rali'});
      signInReturns();

      await repo.signIn(email: email, password: password);

      verifyNever(() => auth.signOut());
    });

    test('conta sem espaço não entra e é desconectada', () async {
      signInReturns();

      await expectLater(
        repo.signIn(email: email, password: password),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.message,
            'message',
            contains('não tem acesso'),
          ),
        ),
      );
      verify(() => auth.signOut()).called(1);
    });

    test('senha errada vira uma mensagem para o usuário', () async {
      when(
        () => auth.signInWithEmailAndPassword(email: email, password: password),
      ).thenThrow(FirebaseAuthException(code: 'invalid-credential'));

      await expectLater(
        repo.signIn(email: email, password: password),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.toString(),
            'message',
            'E-mail ou senha inválidos.',
          ),
        ),
      );
    });

    test('o espaço do dono acompanha o login', () async {
      await db.collection('admins').doc('uid-1').set({'venueId': 'rali'});
      when(() => auth.authStateChanges())
          .thenAnswer((_) => Stream.fromIterable([user, null]));

      expect(await repo.watchOwnerVenueId().toList(), ['rali', null]);
    });
  });

  group('cadastrar o proprietário', () {
    test(
      'cria a conta, o espaço não publicado e envia a confirmação',
      () async {
        when(
          () => auth.createUserWithEmailAndPassword(
            email: email,
            password: password,
          ),
        ).thenAnswer((_) async => credential);
        signInReturns();

        await repo.registerOwner(
          email: email,
          password: password,
          venueName: ' Arena Ouro ',
          address: 'Rua A, 1',
        );

        final venue = await db.collection('venues').doc('arena-ouro').get();
        expect(venue.data(), containsPair('name', 'Arena Ouro'));
        expect(venue.data(), containsPair('address', 'Rua A, 1'));
        expect(venue.data(), containsPair('published', false));
        expect(venue.data(), containsPair('ownerUid', 'uid-1'));
        expect((await db.collection('admins').doc('uid-1').get()).data(), {
          'venueId': 'arena-ouro',
        });
        verify(() => auth.signOut()).called(1);
        verify(() => user.sendEmailVerification()).called(1);
      },
    );

    test('nome repetido ganha um número no endereço', () async {
      await db.collection('venues').doc('arena-ouro').set({'name': 'X'});
      when(
        () => auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        ),
      ).thenAnswer((_) async => credential);
      signInReturns();

      await repo.registerOwner(
        email: email,
        password: password,
        venueName: 'Arena Ouro',
      );

      expect((await db.collection('admins').doc('uid-1').get()).data(), {
        'venueId': 'arena-ouro-2',
      });
    });

    test('nome curto demais é recusado antes de criar a conta', () async {
      await expectLater(
        repo.registerOwner(email: email, password: password, venueName: 'A'),
        throwsA(isA<AuthFailure>()),
      );
      verifyNever(
        () => auth.createUserWithEmailAndPassword(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      );
    });

    test('senha fraca vira uma mensagem para o usuário', () async {
      when(
        () => auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        ),
      ).thenThrow(FirebaseAuthException(code: 'weak-password'));

      await expectLater(
        repo.registerOwner(
          email: email,
          password: password,
          venueName: 'Arena Ouro',
        ),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.message,
            'message',
            contains('pelo menos 6'),
          ),
        ),
      );
    });

    group('e-mail que já tem conta', () {
      setUp(() {
        when(
          () => auth.createUserWithEmailAndPassword(
            email: email,
            password: password,
          ),
        ).thenThrow(FirebaseAuthException(code: 'email-already-in-use'));
      });

      test('com a senha certa, cria o espaço na conta existente', () async {
        signInReturns();

        await repo.registerOwner(
          email: email,
          password: password,
          venueName: 'Arena Sol',
        );

        expect(
          (await db.collection('venues').doc('arena-sol').get()).exists,
          isTrue,
        );
      });

      test('se a conta já tem espaço, não cria outro', () async {
        await db.collection('admins').doc('uid-1').set({'venueId': 'rali'});
        signInReturns();

        await repo.registerOwner(
          email: email,
          password: password,
          venueName: 'Arena Sol',
        );

        expect((await db.collection('venues').get()).docs, isEmpty);
      });

      test('com a senha errada, avisa', () async {
        when(
          () =>
              auth.signInWithEmailAndPassword(email: email, password: password),
        ).thenThrow(FirebaseAuthException(code: 'wrong-password'));

        await expectLater(
          repo.registerOwner(
            email: email,
            password: password,
            venueName: 'Arena Sol',
          ),
          throwsA(
            isA<AuthFailure>().having(
              (f) => f.message,
              'message',
              contains('senha não confere'),
            ),
          ),
        );
      });
    });

    test('sem endereço livre, apaga a conta nova e avisa', () async {
      await db.collection('venues').doc('arena').set({'name': 'X'});
      for (var i = 2; i <= 20; i++) {
        await db.collection('venues').doc('arena-$i').set({'name': 'X'});
      }
      when(
        () => auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        ),
      ).thenAnswer((_) async => credential);

      await expectLater(
        repo.registerOwner(
          email: email,
          password: password,
          venueName: 'Arena',
        ),
        throwsA(
          isA<AuthFailure>().having(
            (f) => f.message,
            'message',
            contains('Não foi possível criar o espaço'),
          ),
        ),
      );
      verify(() => user.delete()).called(1);
    });
  });

  group('e-mail e senha', () {
    test('a redefinição não revela se o e-mail tem conta', () async {
      when(() => auth.sendPasswordResetEmail(email: email))
          .thenThrow(FirebaseAuthException(code: 'user-not-found'));

      await repo.sendPasswordReset(' $email ');
    });

    test('e-mail malformado na redefinição avisa', () async {
      when(() => auth.sendPasswordResetEmail(email: 'x'))
          .thenThrow(FirebaseAuthException(code: 'invalid-email'));

      await expectLater(
        repo.sendPasswordReset('x'),
        throwsA(isA<AuthFailure>()),
      );
    });

    test('falha ao reenviar a confirmação não interrompe', () async {
      when(() => user.sendEmailVerification())
          .thenThrow(FirebaseAuthException(code: 'too-many-requests'));

      await repo.sendEmailVerification();
    });

    test('confere no servidor se o e-mail foi confirmado', () async {
      when(() => user.reload()).thenAnswer((_) async {});
      when(() => user.getIdToken(true)).thenAnswer((_) async => 'token');
      when(() => user.emailVerified).thenReturn(true);

      expect(await repo.refreshEmailVerified(), isTrue);
      verify(() => user.getIdToken(true)).called(1);
    });

    test('sem ninguém logado, o e-mail não está confirmado', () async {
      when(() => auth.currentUser).thenReturn(null);

      expect(await repo.refreshEmailVerified(), isFalse);
    });

    test('sair desconecta a conta', () async {
      await repo.signOut();

      verify(() => auth.signOut()).called(1);
    });
  });
}
