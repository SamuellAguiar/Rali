import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../booking/data/firestore_paths.dart';
import '../../venue/domain/venue.dart';

/// Falha de autenticação com mensagem pronta para exibir ao usuário.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Autenticação do proprietário.
abstract interface class AuthRepository {
  /// Id do espaço do proprietário logado; `null` quando ninguém entrou ou a
  /// conta não é de um proprietário.
  Stream<String?> watchOwnerVenueId();

  Future<void> signIn({required String email, required String password});

  /// Cria a conta do proprietário e o espaço dele, e já entra. O id do espaço
  /// sai do nome (`Arena Ouro` -> `arena-ouro`, com `-2`, `-3`... se já existir).
  Future<void> registerOwner({
    required String email,
    required String password,
    required String venueName,
    String address = '',
  });

  /// Reenvia o e-mail de confirmação da conta do proprietário.
  Future<void> sendEmailVerification();

  /// Atualiza os dados da conta no servidor e diz se o e-mail já foi
  /// confirmado. Publicar o espaço exige isso.
  Future<bool> refreshEmailVerified();

  /// Envia o e-mail de redefinição de senha. Não diz se o e-mail tem conta.
  Future<void> sendPasswordReset(String email);

  Future<void> signOut();
}

/// Login com e-mail e senha. Só conta como proprietário quem tem
/// `admins/{uid}` no Firestore; ter conta no Firebase Auth não basta.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth, this._db);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  Future<String?> _venueOf(String uid) async {
    try {
      final doc = await FirestorePaths.adminsOf(_db).doc(uid).get();
      final venueId = doc.data()?['venueId'];
      return venueId is String && venueId.isNotEmpty ? venueId : null;
    } on FirebaseException {
      return null;
    }
  }

  @override
  Stream<String?> watchOwnerVenueId() => _auth.authStateChanges().asyncMap(
    (user) async => user == null ? null : await _venueOf(user.uid),
  );

  @override
  Future<void> signIn({required String email, required String password}) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final uid = credential.user?.uid;
      if (uid == null || await _venueOf(uid) == null) {
        await _auth.signOut();
        throw const AuthFailure(
          'Essa conta não tem acesso à área do proprietário.',
        );
      }
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_messageFor(e.code));
    }
  }

  @override
  Future<void> registerOwner({
    required String email,
    required String password,
    required String venueName,
    String address = '',
  }) async {
    final nameError = VenueRules.validateName(venueName);
    if (nameError != null) throw AuthFailure(nameError);

    UserCredential credential;
    var existingAccount = false;
    try {
      credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      if (e.code != 'email-already-in-use') {
        throw AuthFailure(_messageFor(e.code));
      }
      // O e-mail já tem conta: se a senha confere, cria o espaço nela.
      try {
        credential = await _auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } on FirebaseAuthException {
        throw const AuthFailure(
          'Esse e-mail já tem conta e a senha não confere. Entre com ela ou '
          'use "Esqueci a senha".',
        );
      }
      if (await _venueOf(credential.user!.uid) != null) return; // já tem espaço
      existingAccount = true;
    }

    try {
      await _createVenue(
        uid: credential.user!.uid,
        name: venueName.trim(),
        address: address.trim(),
      );
    } on Object catch (error) {
      // Apaga a conta nova para o e-mail poder tentar de novo.
      if (!existingAccount) await credential.user?.delete();
      final code = error is FirebaseException ? error.code : 'desconhecido';
      throw AuthFailure(
        'Não foi possível criar o espaço ($code). Tente novamente.',
      );
    }
    // Entra de novo para o app carregar o espaço criado.
    await _auth.signOut();
    await _auth.signInWithEmailAndPassword(email: email, password: password);
    // O espaço só aparece para os clientes depois da confirmação do e-mail.
    await sendEmailVerification();
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      // Não informa se o e-mail tem conta.
      if (e.code == 'invalid-email' || e.code == 'network-request-failed') {
        throw AuthFailure(_messageFor(e.code));
      }
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    try {
      await _auth.currentUser?.sendEmailVerification();
    } on FirebaseAuthException {
      // Pode ser reenviado depois; não impede o cadastro.
    }
  }

  @override
  Future<bool> refreshEmailVerified() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    await user.reload();
    // Renova o token, porque a regra de publicar lê `email_verified`.
    await user.getIdToken(true);
    return _auth.currentUser?.emailVerified ?? false;
  }

  /// Cria `venues/{id}` e `admins/{uid}` na mesma transação.
  Future<void> _createVenue({
    required String uid,
    required String name,
    required String address,
  }) async {
    final base = VenueRules.slugOf(name);
    for (var attempt = 0; attempt < 20; attempt++) {
      final id = attempt == 0 ? base : '$base-${attempt + 1}';
      final venueRef = FirestorePaths.venuesOf(_db).doc(id);
      try {
        await _db.runTransaction((tx) async {
          if ((await tx.get(venueRef)).exists) throw const _VenueIdTaken();
          tx.set(venueRef, {
            'name': name,
            'address': address,
            'ownerUid': uid,
            'createdAt': FieldValue.serverTimestamp(),
            'published': false,
          });
          tx.set(FirestorePaths.adminsOf(_db).doc(uid), {'venueId': id});
        });
        return;
      } on _VenueIdTaken {
        continue;
      }
    }
    throw StateError('Sem id livre para o espaço.');
  }

  @override
  Future<void> signOut() => _auth.signOut();

  static String _messageFor(String code) {
    return switch (code) {
      'invalid-credential' ||
      'wrong-password' ||
      'user-not-found' ||
      'invalid-email' => 'E-mail ou senha inválidos.',
      'email-already-in-use' =>
        'Já existe uma conta com esse e-mail. Entre com ela.',
      'weak-password' => 'Use uma senha com pelo menos 6 caracteres.',
      'too-many-requests' =>
        'Muitas tentativas. Aguarde um instante e tente novamente.',
      'network-request-failed' => 'Sem conexão. Verifique sua internet.',
      _ => 'Não foi possível entrar. Tente novamente.',
    };
  }
}

class _VenueIdTaken implements Exception {
  const _VenueIdTaken();
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) =>
      FirebaseAuthRepository(FirebaseAuth.instance, FirebaseFirestore.instance),
);

/// Espaço do proprietário logado (`null` se ninguém entrou).
final ownerVenueIdProvider = StreamProvider<String?>(
  (ref) => ref.watch(authRepositoryProvider).watchOwnerVenueId(),
);

/// `true` quando há um proprietário autenticado (conta com espaço).
final isSignedInProvider = Provider<AsyncValue<bool>>(
  (ref) => ref.watch(ownerVenueIdProvider).whenData((id) => id != null),
);
