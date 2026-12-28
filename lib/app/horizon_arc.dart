import 'dart:math';

import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// The app's signature: a horizon with a disc of light moving along it in the
/// reading direction.
class HorizonArc extends StatelessWidget {
  const HorizonArc({
    required this.progress,
    this.filled = false,
    this.height = 120,
    super.key,
  });

  /// From 0 to 1.
  final double progress;

  /// Draws the travelled part in gold.
  final bool filled;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Transform.flip(
          flipX: Directionality.of(context) == TextDirection.ltr,
          child: CustomPaint(
            painter: _ArcPainter(
              progress: progress.clamp(0, 1),
              filled: filled,
              gold: colors.gold,
              goldBright: colors.goldBright,
              // Between the border and gold, so the way ahead can be seen.
              line: Color.lerp(colors.border, colors.gold, 0.3)!,
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter({
    required this.progress,
    required this.filled,
    required this.gold,
    required this.goldBright,
    required this.line,
  });

  static const _disc = 7.0;
  static const _glow = 16.0;

  final double progress;
  final bool filled;
  final Color gold;
  final Color goldBright;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final base = size.height - AppSpacing.unit * 2;
    final oval = Rect.fromLTRB(
      _glow,
      _glow,
      size.width - _glow,
      base * 2 - _glow,
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..color = line;
    canvas
      ..drawArc(oval, pi, pi, false, stroke)
      ..drawLine(Offset(0, base), Offset(size.width, base), stroke);
    if (filled && progress > 0) {
      canvas.drawArc(
        oval,
        0,
        -pi * progress,
        false,
        stroke
          ..strokeWidth = 2.5
          ..color = gold
          // Brighter towards the end of the way.
          ..shader = LinearGradient(
            begin: Alignment.centerRight,
            end: Alignment.centerLeft,
            colors: [gold, goldBright],
          ).createShader(oval),
      );
    }
    final angle = pi * progress;
    final sun =
        oval.center +
        Offset(cos(angle) * oval.width / 2, -sin(angle) * oval.height / 2);
    final halo = Rect.fromCircle(center: sun, radius: _glow);
    canvas
      ..drawCircle(
        sun,
        _glow,
        Paint()
          ..shader = RadialGradient(
            colors: [
              goldBright.withValues(alpha: 0.34),
              goldBright.withValues(alpha: 0),
            ],
          ).createShader(halo),
      )
      ..drawCircle(
        sun,
        _disc,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [goldBright, gold],
          ).createShader(Rect.fromCircle(center: sun, radius: _disc)),
      );
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.progress != progress ||
      old.filled != filled ||
      old.gold != gold ||
      old.goldBright != goldBright ||
      old.line != line;
}
