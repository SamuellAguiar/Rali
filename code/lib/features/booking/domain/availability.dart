import '../../../core/constants/booking_rules.dart';
import '../../../core/date_utils.dart';
import 'booking_policy.dart';
import 'court_block.dart';
import 'slot_ref.dart';

enum SlotStatus { free, booked, blocked, past }

/// Horários ocupados num período (reservas e bloqueios).
class Availability {
  Availability({
    Iterable<SlotRef> booked = const [],
    Iterable<CourtBlock> blocks = const [],
  }) : _booked = {for (final s in booked) s.id},
       _blocks = {for (final b in blocks) b.slot.id: b};

  final Set<String> _booked;
  final Map<String, CourtBlock> _blocks;

  bool isBooked(SlotRef slot) => _booked.contains(slot.id);

  CourtBlock? blockOf(SlotRef slot) => _blocks[slot.id];

  /// Reservado e bloqueado têm prioridade sobre "passou".
  SlotStatus statusOf(SlotRef slot, DateTime now) {
    if (isBooked(slot)) return SlotStatus.booked;
    if (_blocks.containsKey(slot.id)) return SlotStatus.blocked;
    if (BookingPolicy.isPast(slot, now)) return SlotStatus.past;
    return SlotStatus.free;
  }

  /// Horas livres (e ainda por vir) de uma quadra num dia.
  List<int> freeHours(String courtId, DateTime date, DateTime now) => [
    for (final h in BookingRules.hours)
      if (statusOf(SlotRef(courtId: courtId, date: date, hour: h), now) ==
          SlotStatus.free)
        h,
  ];

  /// Fração (de 0 a 1) de horários ocupados de uma quadra num dia.
  double occupancy(String courtId, DateTime date, DateTime now) {
    final total = BookingRules.hours.length;
    final free = freeHours(courtId, date, now).length;
    return (total - free) / total;
  }

  /// Próxima hora livre de uma quadra a partir de [now], olhando [days] dias.
  ({DateTime date, int hour})? nextFree(
    String courtId,
    DateTime now, {
    int days = BookingRules.daysAhead,
  }) {
    final today = dateOnly(now);
    for (var d = 0; d < days; d++) {
      final date = today.add(Duration(days: d));
      final hours = freeHours(courtId, date, now);
      if (hours.isNotEmpty) return (date: date, hour: hours.first);
    }
    return null;
  }
}
