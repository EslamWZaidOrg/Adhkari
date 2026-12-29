import 'dart:math';

import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The two icons the icon font does not have, drawn in its style: rounded lines
/// of weight 1.5 on a grid of 24. Like an [Icon], each takes its size and color
/// from the [IconTheme] and says nothing to a screen reader.
abstract class AppGlyph extends StatelessWidget {
  const AppGlyph({this.filled = false, this.size, this.color, super.key});

  final bool filled;
  final double? size;
  final Color? color;

  CustomPainter painter(Color color);

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final side = size ?? theme.size ?? AppIconSize.normal;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: side,
        child: CustomPaint(
          painter: painter(color ?? theme.color ?? context.colors.gold),
        ),
      ),
    );
  }
}

/// A string of prayer beads with its tassel, for the tasbih.
class TasbihGlyph extends AppGlyph {
  const TasbihGlyph({super.filled, super.size, super.color, super.key});

  @override
  CustomPainter painter(Color color) => _BeadsPainter(color, filled: filled);
}

class _BeadsPainter extends CustomPainter {
  const _BeadsPainter(this.color, {required this.filled});

  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.shortestSide / 24);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = color;

    void bead(Offset center, double radius) {
      if (filled) {
        canvas.drawCircle(center, radius + 0.65, fill);
      } else {
        canvas.drawCircle(center, radius, line);
      }
    }

    // The loop: nine beads, open at the foot where the head bead sits.
    const center = Offset(12, 9);
    for (var i = 0; i < 9; i++) {
      final angle = pi / 2 + (i + 1) * 2 * pi / 10;
      bead(center + Offset(cos(angle), sin(angle)) * 7, 1.35);
    }
    bead(const Offset(12, 16.2), 1.8);
    // The tassel.
    line.strokeWidth = 1.5;
    canvas
      ..drawLine(const Offset(12, 18.4), const Offset(12, 22.5), line)
      ..drawLine(const Offset(11.4, 18.6), const Offset(9.4, 21.8), line)
      ..drawLine(const Offset(12.6, 18.6), const Offset(14.6, 21.8), line);
  }

  @override
  bool shouldRepaint(_BeadsPainter old) =>
      old.color != color || old.filled != filled;
}

/// Two open hands raised side by side, for supplications.
class DuaGlyph extends AppGlyph {
  const DuaGlyph({super.filled, super.size, super.color, super.key});

  @override
  CustomPainter painter(Color color) => _HandsPainter(color, filled: filled);
}

class _HandsPainter extends CustomPainter {
  const _HandsPainter(this.color, {required this.filled});

  final Color color;
  final bool filled;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.shortestSide / 24);
    // The hand on the left; the other one mirrors it.
    final hand = Path()
      ..moveTo(6.2, 21.5)
      ..lineTo(6.2, 18.8)
      ..cubicTo(4.4, 17.2, 2.4, 15.2, 2.3, 12.4)
      ..lineTo(2.3, 9)
      ..cubicTo(2.3, 7.3, 4.7, 7.3, 4.7, 9)
      ..lineTo(4.7, 12.5)
      ..lineTo(5.6, 13.4)
      ..lineTo(5.6, 5.2)
      ..cubicTo(5.6, 3.6, 7.9, 3.4, 8.2, 4.6)
      ..cubicTo(8.6, 3.2, 10.9, 3.5, 10.9, 5.2)
      ..lineTo(10.9, 15)
      ..cubicTo(10.9, 16.8, 10.2, 17.8, 9.6, 18.8)
      ..lineTo(9.6, 21.5);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (var side = 0; side < 2; side++) {
      canvas.save();
      if (side == 1) {
        canvas
          ..translate(24, 0)
          ..scale(-1, 1);
      }
      if (filled) canvas.drawPath(hand, Paint()..color = color);
      canvas
        ..drawPath(hand, line)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_HandsPainter old) =>
      old.color != color || old.filled != filled;
}
