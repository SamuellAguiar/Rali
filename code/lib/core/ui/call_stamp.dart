import 'package:flutter/material.dart';

import '../../app/theme/app_theme.dart';
import '../../app/theme/rali_motion.dart';

/// O carimbo do juiz de linha ("Dentro." / "Fora."): bate na tela girando e
/// assenta levemente inclinado. Com "reduzir movimento" ligado, já aparece
/// assentado.
class CallStamp extends StatelessWidget {
  const CallStamp({
    super.key,
    required this.text,
    required this.color,
    this.size = 70,
    this.delay = RaliMotion.stampDelay,
  });

  final String text;
  final Color color;
  final double size;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final label = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        maxLines: 1,
        style: RaliType.display(size, wdth: 118, height: 0.84, color: color),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      return Transform.rotate(
        angle: -0.035,
        alignment: Alignment.bottomLeft,
        child: label,
      );
    }
    // Numa camada própria: só o carimbo é redesenhado enquanto bate.
    return RepaintBoundary(
      child: _Slam(delay: delay, child: label),
    );
  }
}

class _Slam extends StatefulWidget {
  const _Slam({required this.delay, required this.child});

  final Duration delay;
  final Widget child;

  @override
  State<_Slam> createState() => _SlamState();
}

class _SlamState extends State<_Slam> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.delay + RaliMotion.stamp,
  );

  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: Interval(
      widget.delay.inMilliseconds /
          (widget.delay + RaliMotion.stamp).inMilliseconds,
      1,
      curve: Curves.easeOutBack,
    ),
  );

  @override
  void initState() {
    super.initState();
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      builder: (context, child) {
        final v = _t.value.clamp(0.0, 1.2);
        return Opacity(
          opacity: (v * 2).clamp(0.0, 1.0),
          child: Transform.rotate(
            angle: -0.035 - (1 - v) * 0.16,
            alignment: Alignment.bottomLeft,
            child: Transform.scale(
              scale: 1 + (1 - v) * 1.4,
              alignment: Alignment.bottomLeft,
              child: child,
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}
