import 'package:flutter/animation.dart';

/// Durações e curvas das animações. Com `MediaQuery.disableAnimationsOf`
/// ligado, as telas mostram direto o estado final.
abstract final class RaliMotion {
  static const sheet = Duration(milliseconds: 500);
  static const sheetCurve = Cubic(0.2, 0.8, 0.2, 1);

  static const tab = Duration(milliseconds: 450);

  /// A bola cai, quica e deixa a marca no piso do ingresso.
  static const ballDrop = Duration(milliseconds: 1900);

  /// O carimbo "Dentro." / "Fora." batendo na tela.
  static const stamp = Duration(milliseconds: 700);
  static const stampDelay = Duration(milliseconds: 900);

  /// O sol percorrendo o dia (7h, 18h e de volta) nos cartazes das quadras.
  static const sunSweep = Duration(milliseconds: 14000);

  /// A sombra da rede indo até a hora escolhida.
  static const shadow = Duration(milliseconds: 600);

  /// Abertura: quanto tempo ela fica na tela antes de sumir sozinha.
  static const intro = Duration(milliseconds: 2600);

  static const press = Duration(milliseconds: 120);

  /// Quanto da trilha o rodo precisa percorrer para cancelar (de 0 a 1).
  static const rodoThreshold = 0.86;
}
