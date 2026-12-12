import 'package:flutter/material.dart';

/// Exact vector paths matching the 4 provided SVG icons on a 24x24 viewBox.
class AppVectorIcon extends StatelessWidget {
  const AppVectorIcon.home({
    super.key,
    this.size = 24,
    this.color = const Color(0xFF263B36),
  }) : kind = _IconKind.home;

  const AppVectorIcon.menu({
    super.key,
    this.size = 24,
    this.color = const Color(0xFF263B36),
  }) : kind = _IconKind.menu;

  const AppVectorIcon.chevronRight({
    super.key,
    this.size = 24,
    this.color = const Color(0xFF263B36),
  }) : kind = _IconKind.chevronRight;

  const AppVectorIcon.chevronLeft({
    super.key,
    this.size = 24,
    this.color = const Color(0xFF263B36),
  }) : kind = _IconKind.chevronLeft;

  final double size;
  final Color color;
  final _IconKind kind;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _VectorPainter(kind: kind, color: color)),
      ),
    );
  }
}

enum _IconKind { home, menu, chevronRight, chevronLeft }

class _VectorPainter extends CustomPainter {
  const _VectorPainter({required this.kind, required this.color});

  final _IconKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path();
    switch (kind) {
      case _IconKind.home:
        // M6,19H9V13h6v6h3V10L12,5.5L6,10v9ZM4,21V9l8-6l8,6V21H13V15H11v6H4Z
        path
          ..moveTo(6, 19)
          ..lineTo(9, 19)
          ..lineTo(9, 13)
          ..lineTo(15, 13)
          ..lineTo(15, 19)
          ..lineTo(18, 19)
          ..lineTo(18, 10)
          ..lineTo(12, 5.5)
          ..lineTo(6, 10)
          ..close();
        path.fillType = PathFillType.evenOdd;
        final outer = Path()
          ..moveTo(4, 21)
          ..lineTo(4, 9)
          ..lineTo(12, 3)
          ..lineTo(20, 9)
          ..lineTo(20, 21)
          ..lineTo(13, 21)
          ..lineTo(13, 15)
          ..lineTo(11, 15)
          ..lineTo(11, 21)
          ..close();
        final combined = Path.combine(PathOperation.difference, outer, path);
        canvas.drawPath(combined, paint);
        canvas.restore();
        return;

      case _IconKind.menu:
        // M3,18V16H21v2H3Zm0-5V11H21v2H3ZM3,8V6H21V8H3Z
        path
          ..addRect(const Rect.fromLTRB(3, 16, 21, 18))
          ..addRect(const Rect.fromLTRB(3, 11, 21, 13))
          ..addRect(const Rect.fromLTRB(3, 6, 21, 8));
        break;

      case _IconKind.chevronRight:
        // M12.6,12L8,7.4L9.4,6l6,6l-6,6L8,16.6L12.6,12Z
        path
          ..moveTo(12.6, 12)
          ..lineTo(8, 7.4)
          ..lineTo(9.4, 6)
          ..lineTo(15.4, 12)
          ..lineTo(9.4, 18)
          ..lineTo(8, 16.6)
          ..close();
        break;

      case _IconKind.chevronLeft:
        // M10,22L0,12L10,2l1.78,1.77L3.55,12l8.23,8.23L10,22Z
        path
          ..moveTo(10, 22)
          ..lineTo(0, 12)
          ..lineTo(10, 2)
          ..lineTo(11.78, 3.77)
          ..lineTo(3.55, 12)
          ..lineTo(11.78, 20.23)
          ..close();
        break;
    }

    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _VectorPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.color != color;
}
