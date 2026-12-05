import '../../../core/date_utils.dart';
import '../../booking/domain/booking.dart';

/// Relatório das locações de um período. Locação é uma reserva ativa; as
/// canceladas são contadas à parte.
class BookingReport {
  BookingReport(Iterable<Booking> bookings)
    : bookings = List.unmodifiable(bookings);

  final List<Booking> bookings;

  Iterable<Booking> get _active => bookings.where((b) => b.isActive);

  /// Locações (reservas ativas).
  int get rentals => _active.length;

  int get cancelled => bookings.length - rentals;

  /// Clientes distintos (pelo telefone) com ao menos uma locação.
  int get clients => _active.map((b) => b.clientPhone).toSet().length;

  /// Locações por quadra, da mais usada para a menos usada. Agrupa pelo id e
  /// mostra o nome mais recente.
  List<({String court, int count})> get byCourt {
    final counts = <String, ({String court, int count})>{};
    for (final b in _active) {
      final id = b.slot.courtId;
      counts[id] = (court: b.courtName, count: (counts[id]?.count ?? 0) + 1);
    }
    return counts.values.toList()..sort((a, b) {
      final byCount = b.count.compareTo(a.count);
      return byCount != 0 ? byCount : a.court.compareTo(b.court);
    });
  }

  /// CSV separado por `;` (padrão do Excel em português), uma linha por reserva.
  String toCsv() {
    final rows = [
      ['Data', 'Hora', 'Quadra', 'Cliente', 'Telefone', 'Código', 'Status'],
      for (final b in bookings)
        [
          formatDate(b.slot.date),
          hourRange(b.slot.hour),
          b.courtName,
          b.clientName,
          b.clientPhone,
          b.code,
          b.isActive ? 'Ativa' : 'Cancelada',
        ],
    ];
    return rows.map((row) => row.map(_field).join(';')).join('\n');
  }

  /// Escapa o campo e coloca `'` antes de textos que começam com `=`, `+`, `-`
  /// ou `@`, para a planilha não tratar como fórmula.
  static String _field(String value) {
    final safe = value.startsWith(RegExp(r'[=+\-@\t\r]')) ? "'$value" : value;
    final needsQuotes = safe.contains(RegExp(r'[;"\r\n]'));
    return needsQuotes ? '"${safe.replaceAll('"', '""')}"' : safe;
  }
}
