import 'package:flutter/material.dart';

import '../../app/theme/rali_colors.dart';
import '../../features/booking/domain/court.dart';

/// Cores de cada tipo de piso.
extension CourtSurfaceColor on CourtSurface {
  Color get color => switch (this) {
    CourtSurface.saibro => RaliPisos.ouro,
    CourtSurface.rapido => RaliPisos.pedraSabao,
    CourtSurface.grama => RaliPisos.itacolomi,
  };

  /// Tom mais escuro do piso.
  Color get shade => switch (this) {
    CourtSurface.saibro => RaliPisos.ouroSombra,
    CourtSurface.rapido => RaliPisos.pedraSabaoSombra,
    CourtSurface.grama => RaliPisos.itacolomiSombra,
  };
}
