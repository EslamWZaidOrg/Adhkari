import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A calm soft disc with a fine gold ring and [child] in the middle. The child
/// is scaled down to stay inside the ring.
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
                  painter: _DiscPainter(
                    fill: colors.heroGradient,
                    gold: colors.gold,
                    goldBright: colors.goldBright,
                  ),
                ),
              ),
            ),
          ),
          if (child != null)
            SizedBox(
              width: size * 0.64,
              height: size * 0.56,
              child: FittedBox(fit: BoxFit.scaleDown, child: child),
            ),
        ],
      ),
    );
  }
}

class _DiscPainter extends CustomPainter {
  const _DiscPainter({
    required this.fill,
    required this.gold,
    required this.goldBright,
  });

  final Gradient fill;
  final Color gold;
  final Color goldBright;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 1;
    final inner = radius * 0.88;
    final bounds = Rect.fromCircle(center: center, radius: radius);

    Paint ring(double width, double alpha) => Paint()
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

    canvas
      // A faint halo, then the disc and its ring.
      ..drawCircle(center, radius, ring(1, 0.28))
      ..drawCircle(center, inner, Paint()..shader = fill.createShader(bounds))
      ..drawCircle(center, inner, ring(1.4, 0.85));
  }

  @override
  bool shouldRepaint(_DiscPainter old) =>
      old.fill != fill || old.gold != gold || old.goldBright != goldBright;
}
