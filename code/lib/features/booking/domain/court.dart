import 'package:equatable/equatable.dart';

/// Tipo de piso. A cor de cada um está em `RaliPisos`.
enum CourtSurface {
  saibro('Saibro'),
  rapido('Piso rápido'),
  grama('Grama sintética');

  const CourtSurface(this.label);

  final String label;

  static CourtSurface fromName(String? name) => CourtSurface.values.firstWhere(
    (s) => s.name == name,
    orElse: () => CourtSurface.rapido,
  );
}

class Court extends Equatable {
  const Court({
    required this.id,
    required this.name,
    required this.surface,
    this.active = true,
    this.order = 0,
  });

  final String id;

  /// Nome curto, como "Ouro". O título completo é [title].
  final String name;
  final CourtSurface surface;

  /// Quadras desativadas não aparecem para o cliente.
  final bool active;
  final int order;

  String get title => 'Quadra $name';

  Court copyWith({String? name, CourtSurface? surface, bool? active}) => Court(
    id: id,
    name: name ?? this.name,
    surface: surface ?? this.surface,
    active: active ?? this.active,
    order: order,
  );

  @override
  List<Object?> get props => [id, name, surface, active, order];
}
