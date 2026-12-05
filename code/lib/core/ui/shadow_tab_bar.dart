import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/rali_colors.dart';
import '../../app/theme/rali_motion.dart';

/// Barra de abas em que a aba ativa é um paralelogramo que desliza.
class ShadowTabBar extends StatelessWidget {
  const ShadowTabBar({
    super.key,
    required this.currentIndex,
    required this.labels,
    required this.onSelected,
    this.dark = false,
  });

  final int currentIndex;
  final List<String> labels;
  final ValueChanged<int> onSelected;

  /// Versão escura, da área do proprietário.
  final bool dark;

  static const height = 62.0;

  @override
  Widget build(BuildContext context) {
    final animate = !MediaQuery.disableAnimationsOf(context);
    final bg = dark ? RaliColors.ferro2 : RaliColors.cal2;
    final block = dark ? RaliColors.giz : RaliColors.ferro;
    final on = dark ? RaliColors.ferro : RaliColors.cal;
    final off = dark ? RaliColors.giz : RaliColors.ferro;
    final bottom = MediaQuery.paddingOf(context).bottom;

    return Container(
      color: bg,
      padding: EdgeInsets.only(bottom: bottom),
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth / labels.length;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: animate ? RaliMotion.tab : Duration.zero,
                  curve: RaliMotion.sheetCurve,
                  left: currentIndex * w,
                  top: 0,
                  width: w,
                  height: height,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 9,
                    ),
                    child: CustomPaint(painter: _BlockPainter(block)),
                  ),
                ),
                Row(
                  children: [
                    for (final (i, label) in labels.indexed)
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: i == currentIndex,
                          label: label,
                          child: InkWell(
                            onTap: () => onSelected(i),
                            child: Center(
                              child: ExcludeSemantics(
                                child: AnimatedDefaultTextStyle(
                                  duration: animate
                                      ? RaliMotion.tab
                                      : Duration.zero,
                                  style: RaliType.display(
                                    14,
                                    wdth: 108,
                                    weight: 800,
                                    tracking: 0.1,
                                    color: i == currentIndex ? on : off,
                                  ),
                                  child: Text(label),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BlockPainter extends CustomPainter {
  _BlockPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.09, 0)
        ..lineTo(w, 0)
        ..lineTo(w * 0.91, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_BlockPainter old) => old.color != color;
}
