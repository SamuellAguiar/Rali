/// Endereços públicos do app, para compartilhar (link do espaço, ingresso).
abstract final class AppLinks {
  /// Endereço publicado; usado quando o app não roda numa página http(s)
  /// (testes, por exemplo).
  static const fallbackOrigin = 'https://rali-4d19d.web.app';

  /// Origem em uso: a da própria página, ou [fallbackOrigin].
  static String get origin {
    final base = Uri.base;
    if (base.scheme == 'http' || base.scheme == 'https') {
      return base.origin;
    }
    return fallbackOrigin;
  }

  /// Página do espaço, onde o cliente escolhe a quadra e o horário.
  static String venue(String venueId, {String? origin}) =>
      '${origin ?? AppLinks.origin}/e/$venueId';

  /// Ingresso de uma reserva (com o QR Code e o código).
  static String ticket(String venueId, String code, {String? origin}) =>
      '${venue(venueId, origin: origin)}/reserva/$code';
}
