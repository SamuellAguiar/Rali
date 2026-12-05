import 'package:flutter/widgets.dart';

/// Larguras em que o layout muda.
abstract final class Breakpoints {
  /// A partir desta largura o app usa o layout de computador.
  static const desktop = 900.0;
}

extension ResponsiveContext on BuildContext {
  bool get isDesktop => MediaQuery.sizeOf(this).width >= Breakpoints.desktop;
}

/// Centraliza o filho e limita a largura dele.
class MaxWidth extends StatelessWidget {
  const MaxWidth({super.key, this.width = 1200, required this.child});

  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: child,
      ),
    );
  }
}
