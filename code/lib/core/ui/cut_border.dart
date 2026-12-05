import 'package:flutter/material.dart';

/// Borda com o canto inferior direito cortado em diagonal.
class CutCornerBorder extends OutlinedBorder {
  const CutCornerBorder({this.cut = 15, super.side});

  /// Tamanho do corte, em pixels, nos dois lados.
  final double cut;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect, textDirection: textDirection);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final c = cut.clamp(0, rect.shortestSide / 2).toDouble();
    return Path()
      ..moveTo(rect.left, rect.top)
      ..lineTo(rect.right, rect.top)
      ..lineTo(rect.right, rect.bottom - c)
      ..lineTo(rect.right - c, rect.bottom)
      ..lineTo(rect.left, rect.bottom)
      ..close();
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none) return;
    canvas.drawPath(
      getOuterPath(rect),
      side.toPaint()..style = PaintingStyle.stroke,
    );
  }

  @override
  OutlinedBorder copyWith({BorderSide? side, double? cut}) =>
      CutCornerBorder(cut: cut ?? this.cut, side: side ?? this.side);

  @override
  ShapeBorder scale(double t) => CutCornerBorder(cut: cut * t, side: side);
}

/// Recorta o filho com o canto cortado.
class CutCorner extends StatelessWidget {
  const CutCorner({super.key, this.cut = 22, this.color, required this.child});

  final double cut;
  final Color? color;
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: ShapeBorderClipper(shape: CutCornerBorder(cut: cut)),
    child: color == null ? child : ColoredBox(color: color!, child: child),
  );
}
