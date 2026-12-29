import 'dart:math';

import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// A faint lattice of pointed arches behind [child], or filling its parent.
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

  /// The width of one arch and the height of a whole wave.
  static const _width = 40.0;
  static const _height = 64.0;

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // Centered, so that the pattern is cut the same way on both sides.
    final columns = (size.width / 2 / _width).ceil() + 1;
    final rows = (size.height / 2 / _height).ceil() + 1;
    final center = size.center(Offset.zero);
    final lattice = Path();
    for (var x = -columns; x <= columns; x++) {
      // Every other line waves the other way, so two of them meet and part
      // and leave a row of pointed arches between them.
      final swing = x.isEven ? _width / 2 : -_width / 2;
      final left = center.dx + x * _width;
      var top = center.dy - rows * _height;
      lattice.moveTo(left, top);
      for (var y = -rows; y < rows; y++) {
        lattice
          ..cubicTo(
            left,
            top + _height * 0.22,
            left + swing,
            top + _height * 0.28,
            left + swing,
            top + _height / 2,
          )
          ..cubicTo(
            left + swing,
            top + _height * 0.72,
            left,
            top + _height * 0.78,
            left,
            top + _height,
          );
        top += _height;
      }
    }
    final dots = Path();
    for (var x = -columns; x <= columns; x++) {
      for (var y = -rows; y <= rows; y++) {
        dots.addOval(
          Rect.fromCircle(
            center:
                center +
                Offset(
                  x * _width + _width / 2,
                  y * _height + (x.isEven ? 0 : _height / 2),
                ),
            radius: 1.5,
          ),
        );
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
      ..drawPath(dots, Paint()..color = color)
      ..restore();
  }

  @override
  bool shouldRepaint(_LatticePainter old) => old.color != color;
}
