import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/rali_colors.dart';
import 'sun.dart';

/// Logotipo "Rali" com sombra que muda conforme a hora do [Sun].
class RaliWordmark extends StatelessWidget {
  const RaliWordmark({
    super.key,
    required this.size,
    this.hour = 10,
    this.color = RaliColors.ferro,
    this.shade = RaliPisos.ouroSombra,
  });

  final double size;
  final double hour;
  final Color color;
  final Color shade;

  @override
  Widget build(BuildContext context) {
    final sun = Sun(hour.clamp(7, 18).toDouble());
    TextStyle style(Color c) => RaliType.display(
      size,
      wdth: 150,
      height: 0.8,
      tracking: size * -0.025,
      color: c,
    );
    // A linha de base do texto fica um pouco acima do fundo da caixa.
    const baseline = 0.9;
    return Semantics(
      label: 'Rali',
      child: ExcludeSemantics(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Transform(
                alignment: Alignment(-1, baseline * 2 - 1),
                transform: Matrix4.identity()
                  ..setEntry(0, 1, math.tan(sun.skewDegrees * math.pi / 180))
                  ..scaleByDouble(1, -sun.flatten, 1, 1),
                child: OverflowBox(
                  alignment: Alignment.topLeft,
                  minWidth: 0,
                  maxWidth: double.infinity,
                  child: Text('Rali', style: style(shade), softWrap: false),
                ),
              ),
            ),
            Text('Rali', style: style(color), softWrap: false),
          ],
        ),
      ),
    );
  }
}
