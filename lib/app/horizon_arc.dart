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

  /// Draws the travelled part in the accent color.
  final bool filled;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
              accent: scheme.primary,
              line: scheme.outlineVariant,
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
    required this.accent,
    required this.line,
  });

  static const _disc = 12.0;

  final double progress;
  final bool filled;
  final Color accent;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final base = size.height - AppSpacing.unit * 2;
    final oval = Rect.fromLTRB(
      _disc,
      _disc,
      size.width - _disc,
      base * 2 - _disc,
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = line;
    canvas
      ..drawArc(oval, pi, pi, false, stroke)
      ..drawLine(Offset(0, base), Offset(size.width, base), stroke);
    if (filled) {
      canvas.drawArc(
        oval,
        0,
        -pi * progress,
        false,
        stroke
          ..color = accent
          ..strokeWidth = 4,
      );
    }
    final angle = pi * progress;
    canvas.drawCircle(
      oval.center +
          Offset(cos(angle) * oval.width / 2, -sin(angle) * oval.height / 2),
      _disc,
      Paint()..color = accent,
    );
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.progress != progress ||
      old.filled != filled ||
      old.accent != accent ||
      old.line != line;
}
