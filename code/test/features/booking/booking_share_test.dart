import 'package:flutter_test/flutter_test.dart';
import 'package:tennis_booking/core/app_links.dart';
import 'package:tennis_booking/features/booking/domain/booking.dart';
import 'package:tennis_booking/features/booking/domain/booking_share.dart';
import 'package:tennis_booking/features/booking/domain/court.dart';
import 'package:tennis_booking/features/booking/domain/slot_ref.dart';

Booking _booking(
  String code, {
  int hour = 16,
  String name = 'Maria de Souza',
  String phone = '31988123401',
}) => Booking(
  code: code,
  slot: SlotRef(courtId: 'ouro', date: DateTime(2026, 11, 3), hour: hour),
  venueId: 'arena-sol',
  venueName: 'Arena Sol',
  courtName: 'Ouro',
  surface: CourtSurface.saibro,
  clientName: name,
  clientPhone: phone,
  createdAt: DateTime(2026, 10, 31),
);

void main() {
  const origin = 'https://exemplo.web.app';

  group('mensagem de confirmação', () {
    test('uma reserva traz quadra, horário, código e o link do ingresso', () {
      final text = BookingShare.confirmationText([
        _booking('TN-4K7Q'),
      ], origin: origin);

      expect(text, contains('Olá, Maria!'));
      expect(text, contains('Arena Sol'));
      expect(text, contains('Quadra Ouro (Saibro)'));
      expect(text, contains('ter 03/11 · 16h às 17h'));
      expect(text, contains('Código: TN-4K7Q'));
      expect(
        text,
        endsWith('$origin/e/arena-sol/reserva/TN-4K7Q'),
        reason: 'o link do ingresso fecha a mensagem',
      );
    });

    test('duas reservas saem numa só mensagem, com um link para as duas', () {
      final text = BookingShare.confirmationText([
        _booking('TN-AAAA', hour: 16),
        _booking('TN-BBBB', hour: 17),
      ], origin: origin);

      expect(text, contains('Suas reservas no Arena Sol estão confirmadas'));
      expect(text, contains('16h às 17h · código TN-AAAA'));
      expect(text, contains('17h às 18h · código TN-BBBB'));
      expect(text, endsWith('$origin/e/arena-sol/reserva/TN-AAAA,TN-BBBB'));
    });

    test('usa só o primeiro nome', () {
      final text = BookingShare.confirmationText([
        _booking('TN-AAAA', name: '  João   Pedro da Silva '),
      ]);
      expect(text, contains('Olá, João!'));
    });
  });

  group('aviso de cancelamento', () {
    test('traz a reserva, o motivo e o link para reservar outro horário', () {
      final text = BookingShare.cancellationText(
        _booking('TN-4K7Q'),
        reason: '  Chuva forte: a quadra está alagada. ',
        origin: origin,
      );

      expect(text, startsWith('Olá, Maria!'));
      expect(text, contains('Arena Sol foi cancelada pelo espaço'));
      expect(text, contains('Quadra Ouro (Saibro)'));
      expect(text, contains('ter 03/11 · 16h às 17h'));
      expect(text, contains('Código: TN-4K7Q'));
      expect(text, contains('Motivo: Chuva forte: a quadra está alagada.\n'));
      expect(
        text,
        endsWith('$origin/e/arena-sol'),
        reason: 'o link do espaço fecha a mensagem',
      );
    });
  });

  group('link do WhatsApp', () {
    test('abre a conversa com o telefone, com o código do país', () {
      final uri = BookingShare.whatsappUri(
        phone: '(31) 98812-3401',
        text: 'oi',
      );

      expect(uri.host, 'wa.me');
      expect(uri.path, '/5531988123401');
      expect(uri.queryParameters['text'], 'oi');
    });

    test('não repete o 55 de um número que já o traz', () {
      final uri = BookingShare.whatsappUri(phone: '5531988123401', text: 'oi');
      expect(uri.path, '/5531988123401');
    });

    test('sem telefone, o WhatsApp pergunta para quem enviar', () {
      final uri = BookingShare.whatsappUri(text: 'oi');
      expect(uri.path, '/');
    });

    test(
      'a mensagem vai codificada, com acentos, quebras de linha e emoji',
      () {
        final text = BookingShare.confirmationText([_booking('TN-AAAA')]);
        final uri = BookingShare.whatsappUri(phone: '31988123401', text: text);

        expect(uri.toString(), isNot(contains('\n')));
        expect(uri.queryParameters['text'], text);
      },
    );
  });

  group('links do app', () {
    test('espaço e ingresso', () {
      expect(
        AppLinks.venue('arena-sol', origin: origin),
        '$origin/e/arena-sol',
      );
      expect(
        AppLinks.ticket('arena-sol', 'TN-AAAA', origin: origin),
        '$origin/e/arena-sol/reserva/TN-AAAA',
      );
    });

    test('fora de uma página http(s), usa o endereço publicado', () {
      expect(AppLinks.origin, AppLinks.fallbackOrigin);
    });
  });
}
