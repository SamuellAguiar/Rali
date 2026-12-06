import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../../app/theme/rali_colors.dart';
import '../../app/theme/rali_motion.dart';

/// Posição do sol numa hora do dia (de 7,0 a 21,0), usada para desenhar a
/// sombra da rede na quadra. Depois das 18h a quadra usa os refletores.
class Sun {
  const Sun(this.hour);

  final double hour;

  /// Quando a luz natural acaba e os refletores começam.
  static const sunsetHour = 18;

  /// -1 de manhã, 0 ao meio-dia e +1 no fim da tarde.
  double get s => ((hour - 12.5) / 5.5).clamp(-1.1, 1.15).toDouble();

  /// 0 de dia, 1 com os refletores acesos (transição entre 17h36 e 19h).
  double get night => ((hour - 17.6) / 1.4).clamp(0, 1).toDouble();

  /// Comprimento da sombra da rede, em metros.
  double get length => 0.5 + 13 * math.pow(s.abs(), 1.7).toDouble();

  /// Deslocamento horizontal da sombra (negativo: para a esquerda, de manhã).
  double get dx => (s < 0 ? -1 : 1) * length;

  /// Inclinação (em graus) da sombra de uma palavra: usada no logotipo.
  double get skewDegrees => s * 50;

  /// Achatamento (de 0 a 1) da sombra de uma palavra no chão.
  double get flatten => 0.2 + 0.5 * math.pow(s.abs().clamp(0, 1), 1.5);

  /// Largura (eixo `wdth` da Anybody, de 52 a 126) do numeral da hora: estica
  /// quando a sombra está comprida.
  double get numeralWidth {
    if (night > 0) return lerpDouble(length < 4 ? 70 : 110, 118, night)!;
    return (52 + 80 * math.pow(s.abs(), 1.2)).clamp(52, 126).toDouble();
  }

  bool get isNight => hour >= sunsetHour;

  String get lightLabel => isNight ? 'refletores' : 'luz natural';
}

/// Faz o sol percorrer o dia uma vez, das 7h até a hora de agora (com os
/// refletores, se já for noite), e parar ali. Um sol girando sem parar
/// deixaria o app redesenhando a tela inteira a cada quadro, o que trava a
/// rolagem e gasta bateria. Com "reduzir movimento" ligado, o sol já aparece
/// parado.
///
/// Use dentro de um `RepaintBoundary`, envolvendo só o que se move: o
/// [builder] roda a cada quadro enquanto o sol anda.
class SunSweep extends StatefulWidget {
  const SunSweep({
    super.key,
    required this.builder,
    this.restHour,
    this.phase = 0,
    this.running = true,
  });

  /// Recebe a hora do sol (de 7,0 a 21,0).
  final Widget Function(BuildContext context, double hour) builder;

  /// Onde o sol para. Sem valor, é a hora de agora.
  final double? restHour;

  /// Defasagem, em horas, no começo do percurso (vários sóis na mesma tela).
  final double phase;

  /// `false` pausa o sol onde ele está.
  final bool running;

  /// A hora de agora, entre 7h e 21h (o último horário de jogo).
  static double now() {
    final t = DateTime.now();
    return (t.hour + t.minute / 60).clamp(7, 21).toDouble();
  }

  @override
  State<SunSweep> createState() => _SunSweepState();
}

class _SunSweepState extends State<SunSweep>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: RaliMotion.sunSweep,
  );
  late final double _rest = widget.restHour ?? SunSweep.now();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(SunSweep oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (MediaQuery.disableAnimationsOf(context) || !widget.running) {
      _c.stop();
    } else if (!_c.isAnimating && !_c.isCompleted) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.builder(context, _rest);
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final start = (7 + widget.phase).clamp(7, _rest).toDouble();
        final t = Curves.easeInOut.transform(_c.value);
        return widget.builder(context, start + (_rest - start) * t);
      },
    );
  }
}

/// Quadra de tênis vista de cima (23,77 x 10,97 m, com 3 m de folga), com as
/// linhas, a rede e a sombra da hora.
class SunCourtPainter extends CustomPainter {
  SunCourtPainter({
    required this.ground,
    required this.hour,
    this.portrait = false,
    this.cover = false,
    this.shadowStrength = 1,
    this.chalk = RaliColors.giz,
    this.paintGround = true,
    this.ball,
    this.markColor = RaliColors.ferro,
  });

  /// Progresso (de 0 a 1) da animação da bola; `null` não desenha a bola.
  final double? ball;

  /// Cor da marca que a bola deixa no piso.
  final Color markColor;

  /// Cor do piso.
  final Color ground;

  /// Hora do dia (de 7,0 a 21,0).
  final double hour;

  /// Quadra na vertical (`true`) ou na horizontal.
  final bool portrait;

  /// Cobre toda a área, cortando o excesso (`slice`); senão cabe inteira.
  final bool cover;

  /// Intensidade da sombra, de 0 a 1.
  final double shadowStrength;

  final Color chalk;
  final bool paintGround;

  static const _m = 3.0;
  static const _w = 23.77;
  static const _h = 10.97;
  static const _netX = _w / 2;
  static const _netY1 = -0.91;
  static const _netY2 = _h + 0.91;

  @override
  void paint(Canvas canvas, Size size) {
    if (paintGround) {
      canvas.drawRect(Offset.zero & size, Paint()..color = ground);
    }
    final vbW = portrait ? _h + 2 * _m : _w + 2 * _m;
    final vbH = portrait ? _w + 2 * _m : _h + 2 * _m;
    final sx = size.width / vbW, sy = size.height / vbH;
    final scale = cover ? math.max(sx, sy) : math.min(sx, sy);

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(
      (size.width - vbW * scale) / 2,
      (size.height - vbH * scale) / 2,
    );
    canvas.scale(scale);
    canvas.translate(_m, _m);
    if (portrait) {
      // Gira a quadra 90° para ficar em pé.
      canvas.translate(_h, 0);
      canvas.rotate(math.pi / 2);
    }

    final sun = Sun(hour);

    // Linhas.
    final line = Paint()
      ..color = chalk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.13
      ..strokeCap = StrokeCap.square;
    final lines = Path()
      ..moveTo(0, 0)
      ..lineTo(_w, 0)
      ..moveTo(0, _h)
      ..lineTo(_w, _h)
      ..moveTo(0, 1.37)
      ..lineTo(_w, 1.37)
      ..moveTo(0, 9.6)
      ..lineTo(_w, 9.6)
      ..moveTo(0, 0)
      ..lineTo(0, _h)
      ..moveTo(_w, 0)
      ..lineTo(_w, _h)
      ..moveTo(5.485, 1.37)
      ..lineTo(5.485, 9.6)
      ..moveTo(18.285, 1.37)
      ..lineTo(18.285, 9.6)
      ..moveTo(5.485, 5.485)
      ..lineTo(18.285, 5.485)
      ..moveTo(0, 5.485)
      ..lineTo(0.45, 5.485)
      ..moveTo(_w, 5.485)
      ..lineTo(_w - 0.45, 5.485);
    canvas.drawPath(lines, line);

    // Rede (tracejada) e postes.
    final net = Paint()
      ..color = RaliColors.ferro
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.2;
    const dash = 0.28, gap = 0.16;
    for (var y = _netY1; y < _netY2; y += dash + gap) {
      canvas.drawLine(
        Offset(_netX, y),
        Offset(_netX, math.min(y + dash, _netY2)),
        net,
      );
    }
    final post = Paint()..color = RaliColors.ferro;
    canvas.drawCircle(const Offset(_netX, _netY1), 0.26, post);
    canvas.drawCircle(const Offset(_netX, _netY2), 0.26, post);

    // Sombra do sol ou dos refletores.
    final k = shadowStrength * 0.4;
    void shadow(double dx, double dy, double opacity) {
      if (opacity <= 0.001) return;
      final p = Path()
        ..moveTo(_netX, _netY1)
        ..lineTo(_netX, _netY2)
        ..lineTo(_netX + dx, _netY2 + dy)
        ..lineTo(_netX + dx, _netY1 + dy)
        ..close();
      canvas.drawPath(
        p,
        Paint()
          ..color = RaliColors.sombra.withValues(
            alpha: (opacity * k).clamp(0, 1),
          ),
      );
    }

    shadow(sun.dx, -sun.dx * 0.16, 1 - sun.night);
    shadow(-5.2, 1.3, sun.night * 0.95);
    shadow(5.2, -1.3, sun.night * 0.95);

    if (sun.night > 0) {
      canvas.drawRect(
        const Rect.fromLTRB(-60, -60, 100, 100),
        Paint()
          ..color = RaliColors.noite.withValues(
            alpha: sun.night * 0.42 * math.max(shadowStrength, 0.5),
          ),
      );
    }
    if (ball != null) _paintBall(canvas, ball!);
    canvas.restore();
  }

  /// Bola e marca no piso (coordenadas da quadra).
  void _paintBall(Canvas canvas, double t) {
    const spot = Offset(16.4, 3.5);
    // A marca nasce quando a bola toca o piso pela primeira vez.
    final m = Curves.easeOutBack.transform(((t - 0.28) / 0.22).clamp(0, 1));
    if (m > 0) {
      final mark = Paint()..color = markColor.withValues(alpha: 0.9);
      canvas.drawCircle(spot, 0.95 * m, mark);
      canvas.drawCircle(spot, 0.42 * m, Paint()..color = ground);
    }
    // Altura em metros: cai de 12 m e quica três vezes.
    double height() {
      double arc(double from, double to, double peak) {
        final u = ((t - from) / (to - from)).clamp(0, 1).toDouble();
        return peak * 4 * u * (1 - u);
      }

      if (t < 0.28) {
        final u = t / 0.28;
        return 12 * (1 - u * u);
      }
      if (t < 0.52) return arc(0.28, 0.52, 3.4);
      if (t < 0.70) return arc(0.52, 0.70, 1.1);
      if (t < 0.85) return arc(0.70, 0.85, 0.4);
      return 0;
    }

    final fade = (1 - ((t - 0.88) / 0.12)).clamp(0, 1).toDouble();
    if (fade <= 0) return;
    final center = spot + Offset(0, -height());
    // Sombra da bola no chão.
    canvas.drawCircle(
      spot + const Offset(0.15, 0.15),
      0.5,
      Paint()..color = RaliColors.sombra.withValues(alpha: 0.25 * fade),
    );
    canvas.drawCircle(
      center,
      0.55,
      Paint()..color = RaliColors.giz.withValues(alpha: fade),
    );
    canvas.drawPath(
      Path()
        ..moveTo(center.dx - 0.45, center.dy - 0.2)
        ..quadraticBezierTo(
          center.dx,
          center.dy + 0.4,
          center.dx + 0.45,
          center.dy - 0.2,
        ),
      Paint()
        ..color = RaliColors.ferro.withValues(alpha: fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.07,
    );
  }

  @override
  bool shouldRepaint(SunCourtPainter old) =>
      old.ball != ball ||
      old.markColor != markColor ||
      old.hour != hour ||
      old.ground != ground ||
      old.portrait != portrait ||
      old.cover != cover ||
      old.shadowStrength != shadowStrength ||
      old.chalk != chalk;
}

/// A quadra deitada com a sombra de uma [hour]; ocupa a largura toda.
class SunCourt extends StatelessWidget {
  const SunCourt({
    super.key,
    required this.ground,
    required this.hour,
    this.aspectRatio = (23.77 + 6) / (10.97 + 6),
  });

  final Color ground;
  final double hour;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AspectRatio(
      aspectRatio: aspectRatio,
      child: CustomPaint(
        painter: SunCourtPainter(ground: ground, hour: hour),
        size: Size.infinite,
      ),
    ),
  );
}
