import 'dart:math';

import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A faint lattice of eight-fold stars behind [child], or filling its parent.
/// Never put it behind dhikr text or verses.
class GeometricPattern extends StatelessWidget {
  const GeometricPattern({this.opacity = 0.06, this.child, super.key});

  final double opacity;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final art = ExcludeSemantics(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _LatticePainter(
              context.colors.gold.withValues(alpha: opacity),
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    final child = this.child;
    if (child == null) {
      // Fills the parent, and takes no room where the parent has no size.
      return LimitedBox(maxWidth: 0, maxHeight: 0, child: art);
    }
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(child: art),
        child,
      ],
    );
  }
}

/// The outline of two squares turned by 45 degrees against each other, with
/// tips at [radius] from [center].
Path eightPointStar(Offset center, double radius) {
  // Where the edges of the two squares cross.
  final notch = radius * cos(pi / 4) / cos(pi / 8);
  final path = Path();
  for (var i = 0; i < 16; i++) {
    final r = i.isEven ? radius : notch;
    final point = center + Offset(cos(i * pi / 8), sin(i * pi / 8)) * r;
    if (i == 0) {
      path.moveTo(point.dx, point.dy);
    } else {
      path.lineTo(point.dx, point.dy);
    }
  }
  return path..close();
}

class _LatticePainter extends CustomPainter {
  const _LatticePainter(this.color);

  /// The distance between two stars. Their tips touch, which leaves a cross
  /// between every four of them.
  static const _cell = 64.0;

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    const half = _cell / 2;
    final motif = eightPointStar(Offset.zero, half)
      ..addPath(eightPointStar(Offset.zero, half * 0.42), Offset.zero)
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: half * 0.14));
    // Centered, so that the pattern is cut the same way on both sides.
    final columns = (size.width / 2 / _cell).ceil();
    final rows = (size.height / 2 / _cell).ceil();
    final center = size.center(Offset.zero);
    final lattice = Path();
    for (var x = -columns; x <= columns; x++) {
      for (var y = -rows; y <= rows; y++) {
        lattice.addPath(motif, center + Offset(x * _cell, y * _cell));
      }
    }
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..drawPath(
        lattice,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = color,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_LatticePainter old) => old.color != color;
}
