import 'dart:math';

import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/geometric_pattern.dart';
import 'package:material_ui/material_ui.dart';

/// The signature of the app: a gold line rosette with [child] in the middle.
/// The child is scaled down to stay inside the inner circle.
class StarMedallion extends StatelessWidget {
  const StarMedallion({this.size = 176, this.child, super.key});

  final double size;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final child = this.child;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _RosettePainter(
                    gold: colors.gold,
                    goldBright: colors.goldBright,
                  ),
                ),
              ),
            ),
          ),
          if (child != null)
            SizedBox(
              width: size * 0.5,
              height: size * 0.44,
              child: FittedBox(fit: BoxFit.scaleDown, child: child),
            ),
        ],
      ),
    );
  }
}

class _RosettePainter extends CustomPainter {
  const _RosettePainter({required this.gold, required this.goldBright});

  final Color gold;
  final Color goldBright;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 1;
    final bounds = Rect.fromCircle(center: center, radius: radius);

    Paint line(double width, double alpha) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          goldBright.withValues(alpha: alpha),
          gold.withValues(alpha: alpha),
        ],
      ).createShader(bounds);

    // The outer ring, with a bead between every two tips.
    canvas.drawCircle(center, radius, line(1, 0.35));
    final bead = Paint()..color = goldBright;
    for (var i = 0; i < 8; i++) {
      final angle = pi / 8 + i * pi / 4;
      canvas.drawCircle(
        center + Offset(cos(angle), sin(angle)) * radius * 0.86,
        max(1.2, radius * 0.018),
        bead,
      );
    }

    // The two squares, and their echo just inside.
    for (final (scale, width, alpha) in const [
      (1.0, 1.4, 1.0),
      (0.93, 0.8, 0.4),
    ]) {
      for (var square = 0; square < 2; square++) {
        final path = Path();
        for (var i = 0; i < 4; i++) {
          final angle = square * pi / 4 + i * pi / 2;
          final point =
              center + Offset(cos(angle), sin(angle)) * radius * scale;
          if (i == 0) {
            path.moveTo(point.dx, point.dy);
          } else {
            path.lineTo(point.dx, point.dy);
          }
        }
        canvas.drawPath(path..close(), line(width, alpha));
      }
    }

    // The frame of the content.
    canvas
      ..drawCircle(center, radius * 0.62, line(1.2, 0.9))
      ..drawPath(eightPointStar(center, radius * 0.62), line(0.6, 0.22));
  }

  @override
  bool shouldRepaint(_RosettePainter old) =>
      old.gold != gold || old.goldBright != goldBright;
}
