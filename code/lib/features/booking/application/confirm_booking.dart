import '../domain/booking.dart';
import '../domain/booking_failures.dart';
import '../domain/booking_repository.dart';
import '../domain/slot_ref.dart';

/// Resultado de confirmar vários horários de uma vez.
class ConfirmResult {
  const ConfirmResult({required this.created, this.failure});

  /// Reservas que deram certo (na ordem pedida).
  final List<Booking> created;

  /// Primeira falha, se houve. Com [created] vazio, nada foi reservado; com
  /// [created] preenchido, só parte dos horários foi.
  final BookingFailure? failure;

  bool get isComplete => failure == null;
}

/// Reserva os horários em sequência e para na primeira falha, devolvendo o
/// que já foi criado.
Future<ConfirmResult> confirmSlots(
  BookingRepository repository, {
  required List<SlotRef> slots,
  required String clientName,
  required String clientPhone,
}) async {
  final created = <Booking>[];
  for (final slot in slots) {
    try {
      created.add(
        await repository.createBooking(
          slot: slot,
          clientName: clientName,
          clientPhone: clientPhone,
        ),
      );
    } on BookingFailure catch (failure) {
      return ConfirmResult(created: created, failure: failure);
    }
  }
  return ConfirmResult(created: created);
}
