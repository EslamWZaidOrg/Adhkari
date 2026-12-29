import 'dart:math';

import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The star of the app as a compass. The dial turns against [heading], so that
/// its letters show where the world is, and the gold marker stands at [qibla].
/// The mark at the top is where the phone points. It is drawn with plain
/// angles, so it is never mirrored.
class CompassDial extends StatelessWidget {
  const CompassDial({
    required this.size,
    required this.heading,
    required this.qibla,
    required this.aligned,
    required this.letters,
    this.child,
    super.key,
  });

  final double size;
  final double heading;

  /// Null where the direction is not known.
  final double? qibla;
  final bool aligned;

  /// North, east, south and west.
  final List<String> letters;

  /// Drawn in the middle, scaled down to fit.
  final Widget? child;

  @override
  Widget build(BuildContext context) {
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
                  painter: _DialPainter(
                    colors: context.colors,
                    heading: heading,
                    qibla: qibla,
                    aligned: aligned,
                    letters: letters,
                    // Letters grow a little with the text of the phone.
                    fontSize: min(
                      MediaQuery.textScalerOf(context).scale(16),
                      20,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (child != null)
            SizedBox(
              width: size * 0.3,
              height: size * 0.26,
              child: FittedBox(fit: BoxFit.scaleDown, child: child),
            ),
        ],
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  const _DialPainter({
    required this.colors,
    required this.heading,
    required this.qibla,
    required this.aligned,
    required this.letters,
    required this.fontSize,
  });

  final AppColors colors;
  final double heading;
  final double? qibla;
  final bool aligned;
  final List<String> letters;
  final double fontSize;

  /// The room above the ring for the mark of the phone.
  static const _margin = 18.0;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - _margin;
    if (radius <= 0) return;

    /// The point [r] from the center at [degrees] clockwise from the top.
    Offset at(double degrees, double r) {
      final angle = (degrees - 90) * pi / 180;
      return center + Offset(cos(angle), sin(angle)) * r;
    }

    Paint line(Color color, [double width = 1]) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = color;

    canvas.drawCircle(
      center,
      radius,
      aligned ? line(colors.gold, 3) : line(colors.gold.withValues(alpha: 0.5)),
    );
    for (var degrees = 0; degrees < 360; degrees += 6) {
      final major = degrees % 30 == 0;
      canvas.drawLine(
        at(degrees - heading, radius - (major ? 10 : 5)),
        at(degrees - heading, radius - 1),
        line(major ? colors.textSecondary : colors.textMuted, major ? 1.5 : 1),
      );
    }

    // The two squares of the medallion, turning with the dial.
    final star = radius * 0.6;
    for (var square = 0; square < 2; square++) {
      final path = Path();
      for (var i = 0; i < 4; i++) {
        final point = at(square * 45 + i * 90 - heading, star);
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(
        path..close(),
        line(colors.goldBright.withValues(alpha: 0.4)),
      );
    }
    canvas
      ..drawCircle(center, radius * 0.4, Paint()..color = colors.surface)
      ..drawCircle(
        center,
        radius * 0.4,
        line(colors.gold.withValues(alpha: 0.8), 1.2),
      );

    // The letters stay upright while their places turn.
    for (var i = 0; i < letters.length; i++) {
      final painter = TextPainter(
        text: TextSpan(
          text: letters[i],
          style: TextStyle(
            fontFamily: AppFonts.ui,
            fontSize: fontSize,
            fontWeight: i == 0 ? FontWeight.w600 : FontWeight.w500,
            color: i == 0 ? colors.gold : colors.text,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        at(i * 90 - heading, radius - 14 - fontSize * 0.7) -
            painter.size.center(Offset.zero),
      );
      painter.dispose();
    }

    // Where the top of the phone points: filled once it meets the qibla.
    final mark = Path()
      ..moveTo(center.dx - 9, center.dy - radius - 16)
      ..lineTo(center.dx + 9, center.dy - radius - 16)
      ..lineTo(center.dx, center.dy - radius - 3)
      ..close();
    canvas
      ..drawPath(mark, Paint()..color = aligned ? colors.gold : colors.surface)
      ..drawPath(
        mark,
        line(aligned ? colors.gold : colors.textSecondary, 1.5)
          ..strokeJoin = StrokeJoin.round,
      );

    final qibla = this.qibla;
    if (qibla == null) return;
    final direction = qibla - heading;
    canvas.drawLine(
      at(direction, radius * 0.4),
      at(direction, radius - 8),
      line(colors.gold, 3),
    );
    // A diamond on the ring, not a picture of anything.
    final tip = at(direction, radius);
    final along = (at(direction, radius + 1) - tip);
    final across = Offset(-along.dy, along.dx);
    final diamond = Path()
      ..addPolygon([
        tip + along * 13,
        tip + across * 9,
        tip - along * 13,
        tip - across * 9,
      ], true);
    canvas
      ..drawPath(diamond, Paint()..color = colors.gold)
      ..drawPath(diamond, line(colors.surface, 1.5));
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.heading != heading ||
      old.qibla != qibla ||
      old.aligned != aligned ||
      old.fontSize != fontSize ||
      old.colors != colors ||
      old.letters.join() != letters.join();
}
