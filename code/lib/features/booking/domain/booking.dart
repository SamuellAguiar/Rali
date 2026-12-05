import 'package:equatable/equatable.dart';

import 'court.dart';
import 'slot_ref.dart';

enum BookingStatus { active, cancelled }

class Booking extends Equatable {
  const Booking({
    required this.code,
    required this.slot,
    required this.venueId,
    required this.venueName,
    required this.courtName,
    required this.surface,
    required this.clientName,
    required this.clientPhone,
    required this.createdAt,
    this.status = BookingStatus.active,
  });

  /// Código da reserva, também usado como id do documento.
  final String code;
  final SlotRef slot;

  /// Espaço da quadra; o nome fica salvo junto.
  final String venueId;
  final String venueName;
  final String courtName;
  final CourtSurface surface;
  final String clientName;

  /// Somente dígitos, com DDD (10 ou 11 dígitos).
  final String clientPhone;
  final DateTime createdAt;
  final BookingStatus status;

  bool get isActive => status == BookingStatus.active;

  String get courtTitle => 'Quadra $courtName';

  Booking copyWith({BookingStatus? status}) => Booking(
    code: code,
    slot: slot,
    venueId: venueId,
    venueName: venueName,
    courtName: courtName,
    surface: surface,
    clientName: clientName,
    clientPhone: clientPhone,
    createdAt: createdAt,
    status: status ?? this.status,
  );

  @override
  List<Object?> get props => [
    code,
    slot,
    venueId,
    venueName,
    courtName,
    surface,
    clientName,
    clientPhone,
    createdAt,
    status,
  ];
}
