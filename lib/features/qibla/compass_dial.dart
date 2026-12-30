import 'dart:math';

import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/qibla.dart';
import 'package:material_ui/material_ui.dart';

/// The compass. The dial turns against [heading], so that its letters show
/// where the world is, and the gold pointer stands at [qibla]. The mark at the
/// top is where the phone points, and the gold arc between them is what is left
/// to turn. It is drawn with plain angles, so it is never mirrored.
class CompassDial extends StatelessWidget {
  const CompassDial({
    required this.size,
    required this.heading,
    required this.qibla,
    required this.aligned,
    required this.letters,
    this.showTurn = false,
    this.sun,
    super.key,
  });

  /// Under this size only north is written and the ticks are fewer.
  static const compactUnder = 160.0;

  final double size;
  final double heading;

  /// Null where the direction is not known.
  final double? qibla;
  final bool aligned;

  /// North, east, south and west.
  final List<String> letters;

  /// Whether the phone says where it points, so that there is a turn to show.
  final bool showTurn;

  /// Where the sun is now, from true north, to check the compass against it.
  /// Null when it is not to be shown.
  final double? sun;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _DialPainter(
            colors: context.colors,
            heading: heading,
            qibla: qibla,
            aligned: aligned,
            letters: letters,
            showTurn: showTurn,
            sun: sun,
            // Letters grow a little with the text of the phone.
            fontSize: size < compactUnder
                ? 13
                : min(MediaQuery.textScalerOf(context).scale(17), 22),
          ),
        ),
      ),
    ),
  );
}

class _DialPainter extends CustomPainter {
  const _DialPainter({
    required this.colors,
    required this.heading,
    required this.qibla,
    required this.aligned,
    required this.letters,
    required this.showTurn,
    required this.sun,
    required this.fontSize,
  });

  final AppColors colors;
  final double heading;
  final double? qibla;
  final bool aligned;
  final List<String> letters;
  final bool showTurn;
  final double? sun;
  final double fontSize;

  @override
  void paint(Canvas canvas, Size size) {
    final compact = size.shortestSide < CompassDial.compactUnder;
    final center = size.center(Offset.zero);
    // The room around the ring for the mark of the phone and the pointer.
    final margin = compact ? 10.0 : 20.0;
    final radius = size.shortestSide / 2 - margin;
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
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    Paint fill(Color color) => Paint()..color = color;

    final face = aligned
        ? Color.alphaBlend(
            colors.goldBright.withValues(alpha: 0.18),
            colors.surface,
          )
        : colors.surface;
    canvas
      ..drawCircle(center, radius, fill(face))
      ..drawCircle(
        center,
        radius,
        aligned
            ? line(colors.gold, compact ? 3 : 5)
            : line(colors.gold.withValues(alpha: 0.55), 1.5),
      );

    final step = compact ? 30 : 6;
    for (var degrees = 0; degrees < 360; degrees += step) {
      final major = degrees % 30 == 0;
      canvas.drawLine(
        at(
          degrees - heading,
          radius - (major ? radius * 0.085 : radius * 0.04),
        ),
        at(degrees - heading, radius - (compact ? 3 : 6)),
        line(major ? colors.textSecondary : colors.textMuted, major ? 1.5 : 1),
      );
    }

    // The letters stay upright while their places turn.
    for (var i = 0; i < (compact ? 1 : letters.length); i++) {
      final painter = TextPainter(
        text: TextSpan(
          text: letters[i],
          style: TextStyle(
            fontFamily: AppFonts.ui,
            fontSize: fontSize,
            fontWeight: i == 0 ? FontWeight.w600 : FontWeight.w500,
            color: i == 0 ? colors.gold : colors.textSecondary,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        at(i * 90 - heading, radius * 0.86 - fontSize * 0.85) -
            painter.size.center(Offset.zero),
      );
      painter.dispose();
    }

    // The sun, as a ring with rays, between the letters and the middle.
    final sun = this.sun;
    if (sun != null && !compact) {
      final spot = at(sun - heading, radius * 0.56);
      final r = radius * 0.055;
      canvas
        ..drawCircle(spot, r, fill(colors.goldBright))
        ..drawCircle(spot, r, line(colors.gold, 1.5));
      for (var i = 0; i < 8; i++) {
        final angle = i * pi / 4;
        final ray = Offset(cos(angle), sin(angle));
        canvas.drawLine(
          spot + ray * (r * 1.45),
          spot + ray * (r * 2.1),
          line(colors.gold, 2),
        );
      }
    }

    // Where the top of the phone points: filled once it meets the qibla.
    final wide = compact ? 6.0 : 11.0;
    final mark = Path()
      ..moveTo(center.dx - wide, center.dy - radius - margin + 1)
      ..lineTo(center.dx + wide, center.dy - radius - margin + 1)
      ..lineTo(center.dx, center.dy - radius - 2)
      ..close();
    canvas
      ..drawPath(mark, fill(aligned ? colors.gold : colors.surface))
      ..drawPath(mark, line(aligned ? colors.gold : colors.textSecondary, 1.5));

    final qibla = this.qibla;
    if (qibla == null) return;
    final direction = qibla - heading;

    // What is left to turn, the short way round.
    final turn = turnBetween(0, normalizeDegrees(direction));
    if (showTurn && !aligned && !compact) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius * 0.52),
        -pi / 2,
        turn * pi / 180,
        false,
        line(colors.goldBright.withValues(alpha: 0.45), radius * 0.075),
      );
    }

    // The pointer: a long blade in two shades, with a short tail.
    final tip = at(direction, radius * (compact ? 0.82 : 0.74));
    final tail = at(direction + 180, radius * 0.2);
    final left = at(direction - 90, radius * (compact ? 0.15 : 0.11));
    final right = at(direction + 90, radius * (compact ? 0.15 : 0.11));
    final bright = Path()..addPolygon([tip, left, tail], true);
    final deep = Path()..addPolygon([tip, right, tail], true);
    canvas
      ..drawPath(bright, fill(colors.goldBright))
      ..drawPath(deep, fill(colors.gold))
      ..drawCircle(center, radius * 0.07, fill(colors.surface))
      ..drawCircle(center, radius * 0.07, line(colors.gold, 1.5));

    // A diamond on the ring, not a picture of anything.
    final on = at(direction, radius);
    final reach = margin - (compact ? 3 : 5);
    final along = at(direction, radius + 1) - on;
    final across = Offset(-along.dy, along.dx);
    final diamond = Path()
      ..addPolygon([
        on + along * reach,
        on + across * (reach * 0.75),
        on - along * reach,
        on - across * (reach * 0.75),
      ], true);
    canvas
      ..drawPath(diamond, fill(colors.gold))
      ..drawPath(diamond, line(colors.surface, 1.5));
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.heading != heading ||
      old.qibla != qibla ||
      old.aligned != aligned ||
      old.showTurn != showTurn ||
      old.sun != sun ||
      old.fontSize != fontSize ||
      old.colors != colors ||
      old.letters.join() != letters.join();
}
