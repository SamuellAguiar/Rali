/// Erros de regra de negócio, com mensagem pronta para mostrar ao usuário.
sealed class BookingFailure implements Exception {
  const BookingFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// O horário já foi reservado, está bloqueado, já passou ou a quadra não existe.
class SlotUnavailable extends BookingFailure {
  const SlotUnavailable([
    super.message = 'Esse horário não está mais disponível.',
  ]);
}

/// O cliente já tem o máximo de reservas ativas no dia.
class DailyLimitReached extends BookingFailure {
  const DailyLimitReached()
    : super(
        'Você já tem 2 reservas nesse dia. Cancele uma para reservar outra.',
      );
}

/// Nome, telefone ou código inválidos.
class InvalidBookingData extends BookingFailure {
  const InvalidBookingData(super.message);
}

class BookingNotFound extends BookingFailure {
  const BookingNotFound()
    : super('Não encontramos uma reserva com esse código.');
}

class AlreadyCancelled extends BookingFailure {
  const AlreadyCancelled() : super('Essa reserva já foi cancelada.');
}
