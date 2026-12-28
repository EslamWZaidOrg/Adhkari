import 'dart:math';

import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A gold arc on a border track, clockwise from the top. The ring says nothing
/// to screen readers: its [child] or the text beside it must.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    required this.value,
    this.size = 64,
    this.stroke = 4,
    this.child,
    super.key,
  });

  /// From 0 to 1.
  final double value;
  final double size;
  final double stroke;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final child = this.child;
    final inner = max(0.0, (size - stroke * 2) * 0.74);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: value.clamp(0, 1)),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : AppMotion.standard,
                  curve: AppMotion.curve,
                  builder: (context, value, _) => CustomPaint(
                    painter: _RingPainter(
                      value: value,
                      stroke: stroke,
                      track: colors.border,
                      gold: colors.gold,
                      goldBright: colors.goldBright,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (child != null)
            SizedBox.square(
              dimension: inner,
              child: FittedBox(fit: BoxFit.scaleDown, child: child),
            ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.value,
    required this.stroke,
    required this.track,
    required this.gold,
    required this.goldBright,
  });

  final double value;
  final double stroke;
  final Color track;
  final Color gold;
  final Color goldBright;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawOval(rect, paint);
    if (value <= 0) return;
    paint
      ..strokeCap = StrokeCap.round
      ..color = gold
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [goldBright, gold],
      ).createShader(rect);
    canvas.drawArc(rect, -pi / 2, 2 * pi * value, false, paint);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value ||
      old.stroke != stroke ||
      old.track != track ||
      old.gold != gold ||
      old.goldBright != goldBright;
}
