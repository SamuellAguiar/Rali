import 'dart:async';

import 'package:tennis_booking/features/auth/data/auth_repository.dart';

/// Implementação em memória de [AuthRepository] para testes.
///
/// Quem entra é dono de [venueId] (por padrão `rali`).
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({bool signedIn = false, this.venueId = 'rali'})
    : _current = signedIn ? venueId : null;

  final String venueId;
  final _controller = StreamController<String?>.broadcast();
  String? _current;

  /// Se o e-mail da conta já foi confirmado (publicar o espaço exige isso).
  bool emailVerified = false;

  /// Quantas vezes o e-mail de confirmação foi enviado.
  int verificationEmailsSent = 0;

  /// E-mails para os quais a redefinição de senha foi pedida.
  final passwordResets = <String>[];

  @override
  Future<void> sendPasswordReset(String email) async =>
      passwordResets.add(email);

  @override
  Future<void> sendEmailVerification() async => verificationEmailsSent++;

  @override
  Future<bool> refreshEmailVerified() async => emailVerified;

  /// Dados do último cadastro, para os testes conferirem.
  ({String email, String venueName, String address})? lastRegistration;

  @override
  Stream<String?> watchOwnerVenueId() async* {
    yield _current;
    yield* _controller.stream;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    if (password != 'correta') {
      throw const AuthFailure('E-mail ou senha inválidos.');
    }
    _current = venueId;
    _controller.add(_current);
  }

  @override
  Future<void> registerOwner({
    required String email,
    required String password,
    required String venueName,
    String address = '',
  }) async {
    if (password.length < 6) {
      throw const AuthFailure('Use uma senha com pelo menos 6 caracteres.');
    }
    lastRegistration = (email: email, venueName: venueName, address: address);
    // O cadastro de verdade envia o e-mail de confirmação.
    verificationEmailsSent++;
    _current = venueId;
    _controller.add(_current);
  }

  @override
  Future<void> signOut() async {
    _current = null;
    _controller.add(null);
  }
}
