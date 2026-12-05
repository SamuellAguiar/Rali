import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/rali_colors.dart';
import '../../app/theme/rali_motion.dart';

/// "Passe o rodo": para confirmar o cancelamento, o cliente arrasta o rodo (o
/// cabo que alisa o saibro entre um jogo e outro) pela trilha inteira. Um
/// toque sem arrastar não confirma; se soltar antes do fim, o rodo volta.
///
/// Acessibilidade: o leitor de tela aciona direto (`onTap` semântico) e, com
/// o teclado, Enter ou Espaço também confirmam sem arrastar.
class RodoSlider extends StatefulWidget {
  const RodoSlider({
    super.key,
    required this.label,
    required this.onCompleted,
    this.trackColor = RaliPisos.pedraSabaoSombra,
  });

  final String label;
  final VoidCallback onCompleted;

  /// Cor da trilha (o tom de sombra do piso da quadra).
  final Color trackColor;

  static const thumbWidth = 60.0;
  static const height = 56.0;

  @override
  State<RodoSlider> createState() => _RodoSliderState();
}

class _RodoSliderState extends State<RodoSlider>
    with SingleTickerProviderStateMixin {
  late final AnimationController _back = AnimationController(
    vsync: this,
    duration: RaliMotion.sheet,
  );

  /// Quanto da trilha o rodo já percorreu (de 0 a 1).
  double _p = 0;
  double _from = 0;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _back.addListener(() {
      if (_back.isAnimating) setState(() => _p = _from * (1 - _back.value));
    });
  }

  @override
  void dispose() {
    _back.dispose();
    super.dispose();
  }

  void _complete() {
    if (_done) return;
    _done = true;
    HapticFeedback.mediumImpact();
    widget.onCompleted();
  }

  void _release() {
    if (_p >= RaliMotion.rodoThreshold) {
      setState(() => _p = 1);
      _complete();
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _p = 0);
      return;
    }
    _from = _p;
    _back.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      onTap: _complete,
      child: Focus(
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              (event.logicalKey == LogicalKeyboardKey.enter ||
                  event.logicalKey == LogicalKeyboardKey.space)) {
            _complete();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: ExcludeSemantics(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final max = constraints.maxWidth - RodoSlider.thumbWidth;
              return SizedBox(
                height: RodoSlider.height,
                child: ClipRect(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: ColoredBox(color: widget.trackColor),
                      ),
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        width: RodoSlider.thumbWidth + max * _p,
                        child: const ColoredBox(color: RaliColors.perigo),
                      ),
                      Positioned.fill(
                        child: Padding(
                          padding: const EdgeInsets.only(
                            left: RodoSlider.thumbWidth + 4,
                            right: 8,
                          ),
                          child: Center(
                            child: Opacity(
                              opacity: (1 - _p * 1.4).clamp(0, 1).toDouble(),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      widget.label,
                                      style: RaliType.display(
                                        14,
                                        wdth: 108,
                                        weight: 800,
                                        tracking: 0.1,
                                        color: RaliColors.giz,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Icon(
                                      Icons.arrow_forward,
                                      size: 18,
                                      color: RaliColors.giz,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: max * _p,
                        top: 0,
                        bottom: 0,
                        width: RodoSlider.thumbWidth,
                        child: MouseRegion(
                          cursor: SystemMouseCursors.grab,
                          child: GestureDetector(
                            key: const ValueKey('rodo-cabo'),
                            behavior: HitTestBehavior.opaque,
                            onHorizontalDragStart: (_) => _back.stop(),
                            onHorizontalDragUpdate: (d) => setState(
                              () => _p = (_p + d.delta.dx / max).clamp(0, 1),
                            ),
                            onHorizontalDragEnd: (_) => _release(),
                            onHorizontalDragCancel: _release,
                            child: const ColoredBox(
                              color: RaliColors.ferro,
                              child: Center(child: _BroomIcon()),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BroomIcon extends StatelessWidget {
  const _BroomIcon();

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size.square(30), painter: _BroomPainter());
}

/// O rodo: o cabo na diagonal e as três cerdas.
class _BroomPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = RaliColors.cal
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square;
    canvas.scale(size.width / 32);
    p.strokeWidth = 2.4;
    canvas.drawLine(const Offset(6, 5), const Offset(19, 18), p);
    p.strokeWidth = 2;
    for (final (a, b) in const [
      (Offset(16, 15), Offset(25, 24)),
      (Offset(13, 18), Offset(22, 27)),
      (Offset(19, 12), Offset(28, 21)),
    ]) {
      canvas.drawLine(a, b, p);
    }
  }

  @override
  bool shouldRepaint(_BroomPainter old) => false;
}
