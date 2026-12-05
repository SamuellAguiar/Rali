import 'package:flutter_test/flutter_test.dart';
import 'package:tennis_booking/features/admin/domain/booking_report.dart';
import 'package:tennis_booking/features/booking/domain/booking.dart';
import 'package:tennis_booking/features/booking/domain/court.dart';
import 'package:tennis_booking/features/booking/domain/slot_ref.dart';

Booking _b(
  String code, {
  required String court,
  required String name,
  required String phone,
  int hour = 16,
  BookingStatus status = BookingStatus.active,
}) => Booking(
  code: code,
  slot: SlotRef(courtId: court, date: DateTime(2026, 11, 3), hour: hour),
  venueId: 'rali',
  venueName: 'Rali',
  courtName: court,
  surface: CourtSurface.saibro,
  clientName: name,
  clientPhone: phone,
  createdAt: DateTime(2026, 10, 31),
  status: status,
);

/// Mesma quadra (mesmo id) com o nome que ela tinha na hora da reserva.
Booking _renamed(Booking b, String courtName) => Booking(
  code: b.code,
  slot: b.slot,
  venueId: b.venueId,
  venueName: b.venueName,
  courtName: courtName,
  surface: b.surface,
  clientName: b.clientName,
  clientPhone: b.clientPhone,
  createdAt: b.createdAt,
);

void main() {
  final report = BookingReport([
    _b('TN-AAAA', court: 'Ouro', name: 'Ana Lima', phone: '31988123401'),
    _b(
      'TN-BBBB',
      court: 'Ouro',
      name: 'Ana Lima',
      phone: '31988123401',
      hour: 17,
    ),
    _b('TN-CCCC', court: 'Itacolomi', name: 'Bruno Reis', phone: '31999990000'),
    _b(
      'TN-DDDD',
      court: 'Itacolomi',
      name: 'Carla Dias',
      phone: '31977776666',
      status: BookingStatus.cancelled,
    ),
  ]);

  test('conta só as reservas ativas como locações', () {
    expect(report.rentals, 3);
    expect(report.cancelled, 1);
  });

  test('clientes distintos pelo telefone, só de quem locou', () {
    expect(report.clients, 2);
  });

  test('locações por quadra, da mais usada para a menos usada', () {
    expect(report.byCourt, [
      (court: 'Ouro', count: 2),
      (court: 'Itacolomi', count: 1),
    ]);
  });

  test('o CSV identifica o cliente em cada linha', () {
    final lines = report.toCsv().split('\n');
    expect(lines.first, 'Data;Hora;Quadra;Cliente;Telefone;Código;Status');
    expect(
      lines[1],
      '03/11/2026;16:00–17:00;Ouro;Ana Lima;31988123401;TN-AAAA;Ativa',
    );
    expect(lines.last, endsWith('TN-DDDD;Cancelada'));
    expect(lines, hasLength(5));
  });

  test('o CSV protege campos com ponto e vírgula ou aspas', () {
    final csv = BookingReport([
      _b(
        'TN-EEEE',
        court: 'Ouro',
        name: 'Ana "Lu"; Lima',
        phone: '31988123401',
      ),
    ]).toCsv();
    expect(csv, contains('"Ana ""Lu""; Lima"'));
  });

  test('sem reservas, o relatório é zero e não quebra', () {
    final empty = BookingReport(const []);
    expect(empty.rentals, 0);
    expect(empty.clients, 0);
    expect(empty.byCourt, isEmpty);
  });

  test('o CSV não deixa um nome virar fórmula na planilha', () {
    final csv = BookingReport([
      _b(
        'TN-FFFF',
        court: 'Ouro',
        name: '=HYPERLINK("x")',
        phone: '31988123401',
      ),
      _b(
        'TN-GGGG',
        court: 'Ouro',
        name: '@SOMA(A1) Silva',
        phone: '31988123402',
      ),
    ]).toCsv();
    expect(csv, contains('"\'=HYPERLINK(""x"")"'));
    expect(csv, contains(";'@SOMA(A1) Silva;"));
  });

  test('renomear a quadra não a divide em duas linhas do relatório', () {
    final renamed = BookingReport([
      _b('TN-HHHH', court: 'ouro', name: 'Ana Lima', phone: '31988123401'),
      _renamed(
        _b('TN-IIII', court: 'ouro', name: 'Bruno Reis', phone: '31999990000'),
        'Ouro Velho',
      ),
    ]);
    expect(renamed.byCourt, [(court: 'Ouro Velho', count: 2)]);
  });
}
