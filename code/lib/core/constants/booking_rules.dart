/// Regras fixas do agendamento (Documento de Visão, seção 3.2).
abstract final class BookingRules {
  /// Cada reserva ocupa exatamente uma hora.
  static const slotDuration = Duration(hours: 1);

  /// Máximo de reservas ativas de um mesmo cliente no mesmo dia.
  static const maxBookingsPerClientPerDay = 2;

  /// Primeiro horário do dia (início da primeira hora reservável).
  static const openingHour = 7;

  /// Fim do expediente: a última hora reservável começa às 21h.
  static const closingHour = 22;

  /// Quantos dias, contando hoje, aparecem para reserva.
  static const daysAhead = 7;

  /// Horas reserváveis de um dia: 7, 8, ..., 21.
  static List<int> get hours => [
    for (var h = openingHour; h < closingHour; h++) h,
  ];
}
