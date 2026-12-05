import '../../../core/app_links.dart';
import '../../../core/date_utils.dart';
import 'booking.dart';

/// Mensagens e link do WhatsApp: a confirmação de uma ou mais reservas e o
/// aviso de cancelamento feito pelo proprietário.
abstract final class BookingShare {
  /// Mensagem de confirmação. [origin] troca o endereço do app (testes).
  static String confirmationText(List<Booking> bookings, {String? origin}) {
    assert(bookings.isNotEmpty, 'Nada para confirmar.');
    final first = bookings.first;
    final name = _firstName(first.clientName);
    final link = AppLinks.ticket(
      first.venueId,
      bookings.map((b) => b.code).join(','),
      origin: origin,
    );

    final buffer = StringBuffer();
    if (bookings.length == 1) {
      buffer
        ..writeln(
          'Olá, $name! Sua reserva no ${first.venueName} está confirmada. 🎾',
        )
        ..writeln()
        ..writeln('${first.courtTitle} (${first.surface.label})')
        ..writeln(_when(first))
        ..writeln('Código: ${first.code}');
    } else {
      buffer
        ..writeln(
          'Olá, $name! Suas reservas no ${first.venueName} estão '
          'confirmadas. 🎾',
        )
        ..writeln();
      for (final b in bookings) {
        buffer.writeln('• ${b.courtTitle} · ${_when(b)} · código ${b.code}');
      }
    }
    buffer
      ..writeln()
      ..writeln('Ingresso com QR Code:')
      ..write(link);
    return buffer.toString();
  }

  /// Aviso do proprietário de que cancelou a reserva, com o [reason] e o link
  /// para o cliente escolher outro horário. [origin] troca o endereço do app
  /// (testes).
  static String cancellationText(
    Booking booking, {
    required String reason,
    String? origin,
  }) {
    final name = _firstName(booking.clientName);
    return [
      'Olá, $name! Sua reserva no ${booking.venueName} foi cancelada '
          'pelo espaço.',
      '',
      '${booking.courtTitle} (${booking.surface.label})',
      _when(booking),
      'Código: ${booking.code}',
      '',
      'Motivo: ${reason.trim()}',
      '',
      'Para escolher outro horário:',
      AppLinks.venue(booking.venueId, origin: origin),
    ].join('\n');
  }

  /// Link `wa.me` que abre o WhatsApp com [text] pronto. Com [phone] (só
  /// dígitos, com DDD) abre a conversa com esse número; sem ele, o WhatsApp
  /// pergunta para quem enviar.
  static Uri whatsappUri({String? phone, required String text}) {
    final digits = phone?.replaceAll(RegExp(r'\D'), '');
    final hasPhone = digits != null && digits.isNotEmpty;
    return Uri(
      scheme: 'https',
      host: 'wa.me',
      path: hasPhone ? _withCountryCode(digits) : '/',
      queryParameters: {'text': text},
    );
  }

  /// Telefones do app são nacionais (DDD + número); o WhatsApp quer o `55`.
  static String _withCountryCode(String digits) =>
      digits.startsWith('55') && digits.length > 11 ? digits : '55$digits';

  static String _firstName(String fullName) {
    final first = fullName.trim().split(RegExp(r'\s+')).first;
    return first.isEmpty ? fullName.trim() : first;
  }

  static String _when(Booking b) {
    final day = formatDayMonth(b.slot.date);
    return '${weekdayShort(b.slot.date).toLowerCase()} $day · '
        '${hourLabel(b.slot.hour)} às ${hourLabel(b.slot.hour + 1)}';
  }
}
