import 'package:equatable/equatable.dart';

import 'slot_ref.dart';

/// Horário bloqueado pelo proprietário. O motivo fica em
/// `AdminRepository.watchBlockNotes`.
class CourtBlock extends Equatable {
  const CourtBlock({required this.slot});

  final SlotRef slot;

  @override
  List<Object?> get props => [slot];
}
