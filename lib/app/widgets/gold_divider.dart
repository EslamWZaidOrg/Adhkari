import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A short hairline with a small diamond in the middle.
class GoldDivider extends StatelessWidget {
  const GoldDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Center(
        heightFactor: 1,
        child: RepaintBoundary(
          child: CustomPaint(
            size: const Size(144, 16),
            painter: _DividerPainter(context.colors.goldBright),
          ),
        ),
      ),
    );
  }
}

class _DividerPainter extends CustomPainter {
  const _DividerPainter(this.color);

  static const _diamond = 4.0;
  static const _gap = 6.0;

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    // The lines fade away from the diamond.
    for (final (from, to) in [
      (Offset(0, center.dy), Offset(center.dx - _diamond - _gap, center.dy)),
      (
        Offset(size.width, center.dy),
        Offset(center.dx + _diamond + _gap, center.dy),
      ),
    ]) {
      canvas.drawLine(
        from,
        to,
        Paint()
          ..strokeWidth = 1
          ..shader = LinearGradient(
            colors: [color.withValues(alpha: 0), color],
            begin: from.dx < to.dx
                ? Alignment.centerLeft
                : Alignment.centerRight,
            end: from.dx < to.dx ? Alignment.centerRight : Alignment.centerLeft,
          ).createShader(Rect.fromPoints(from, to).inflate(1)),
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(center.dx, center.dy - _diamond)
        ..lineTo(center.dx + _diamond, center.dy)
        ..lineTo(center.dx, center.dy + _diamond)
        ..lineTo(center.dx - _diamond, center.dy)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_DividerPainter old) => old.color != color;
}
