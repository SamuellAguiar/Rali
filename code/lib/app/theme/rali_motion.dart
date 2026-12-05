import 'package:flutter/animation.dart';

/// Durações e curvas das animações. Com `MediaQuery.disableAnimationsOf`
/// ligado, as telas mostram direto o estado final.
abstract final class RaliMotion {
  static const sheet = Duration(milliseconds: 500);
  static const sheetCurve = Cubic(0.2, 0.8, 0.2, 1);

  static const tab = Duration(milliseconds: 450);

  static const ballDrop = Duration(milliseconds: 1900);

  static const press = Duration(milliseconds: 120);
}
