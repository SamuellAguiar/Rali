import 'package:equatable/equatable.dart';

import '../../../core/date_utils.dart';

/// Um horário de uma hora numa quadra.
class SlotRef extends Equatable {
  SlotRef({required this.courtId, required DateTime date, required this.hour})
    : date = dateOnly(date);

  final String courtId;
  final DateTime date;

  /// Hora em que o horário começa (0 a 23).
  final int hour;

  /// Identificador estável, usado como id dos documentos de trava no banco:
  /// `ouro_20261103_16`. Dois pedidos para o mesmo horário disputam o mesmo
  /// documento, o que garante uma única reserva ativa.
  String get id =>
      '${courtId}_${dateKey(date).replaceAll('-', '')}_'
      '${hour.toString().padLeft(2, '0')}';

  DateTime get start => DateTime(date.year, date.month, date.day, hour);

  DateTime get end => start.add(const Duration(hours: 1));

  @override
  List<Object?> get props => [courtId, date, hour];
}
