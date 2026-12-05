import 'package:equatable/equatable.dart';

/// Um espaço (arena) com suas quadras. Cada proprietário tem o seu: as quadras,
/// os bloqueios e as reservas pertencem a um espaço e só o dono o administra.
class Venue extends Equatable {
  const Venue({
    required this.id,
    required this.name,
    this.address = '',
    this.published = false,
  });

  /// Identificador legível e único, usado na URL (`/e/arena-ouro`).
  final String id;
  final String name;

  /// Endereço mostrado ao cliente (opcional).
  final String address;

  /// Só espaços publicados aparecem para os clientes. O espaço nasce não
  /// publicado e o dono o publica depois de confirmar o e-mail.
  final bool published;

  @override
  List<Object?> get props => [id, name, address, published];
}

/// Regras do nome e do endereço de um espaço (as `firestore.rules` repetem os
/// limites).
abstract final class VenueRules {
  static const minNameLength = 3;
  static const maxNameLength = 40;
  static const maxAddressLength = 80;

  /// `Arena Ouro Preto` -> `arena-ouro-preto`: só letras minúsculas, dígitos e
  /// hífen, para servir de id de documento e de trecho da URL.
  static String slugOf(String name) {
    const from = 'áàâãäéèêëíìîïóòôõöúùûüç';
    const to = 'aaaaaeeeeiiiiooooouuuuc';
    final buffer = StringBuffer();
    for (final rune in name.toLowerCase().runes) {
      final ch = String.fromCharCode(rune);
      final i = from.indexOf(ch);
      buffer.write(i >= 0 ? to[i] : ch);
    }
    final slug = buffer
        .toString()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return slug.isEmpty ? 'espaco' : slug;
  }

  /// Mensagem de erro do nome, ou `null` se estiver bom.
  static String? validateName(String? name) {
    final value = (name ?? '').trim();
    if (value.length < minNameLength) {
      return 'Informe o nome do espaço (mínimo $minNameLength letras).';
    }
    if (value.length > maxNameLength) {
      return 'Use no máximo $maxNameLength letras no nome do espaço.';
    }
    return null;
  }
}
