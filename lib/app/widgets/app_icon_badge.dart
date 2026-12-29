import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// The strips of the two squares of the star, in the coordinates of
/// store/icon.svg. Change both together.
const List<List<Offset>> _star = [
  [
    Offset(74.51, 50.77),
    Offset(74.51, 74.51),
    Offset(63.91, 74.51),
    Offset(66.63, 71.79),
    Offset(71.79, 71.79),
    Offset(71.79, 48.05),
  ],
  [
    Offset(57.23, 74.51),
    Offset(33.49, 74.51),
    Offset(33.49, 63.91),
    Offset(36.21, 66.63),
    Offset(36.21, 71.79),
    Offset(59.95, 71.79),
  ],
  [
    Offset(33.49, 57.23),
    Offset(33.49, 33.49),
    Offset(44.09, 33.49),
    Offset(41.37, 36.21),
    Offset(36.21, 36.21),
    Offset(36.21, 59.95),
  ],
  [
    Offset(50.77, 33.49),
    Offset(74.51, 33.49),
    Offset(74.51, 44.09),
    Offset(71.79, 41.37),
    Offset(71.79, 36.21),
    Offset(48.05, 36.21),
  ],
  [
    Offset(70.79, 66.21),
    Offset(54, 83),
    Offset(46.51, 75.51),
    Offset(50.35, 75.51),
    Offset(54, 79.15),
    Offset(70.79, 62.37),
  ],
  [
    Offset(41.79, 70.79),
    Offset(25, 54),
    Offset(32.49, 46.51),
    Offset(32.49, 50.35),
    Offset(28.85, 54),
    Offset(45.63, 70.79),
  ],
  [
    Offset(37.21, 41.79),
    Offset(54, 25),
    Offset(61.49, 32.49),
    Offset(57.65, 32.49),
    Offset(54, 28.85),
    Offset(37.21, 45.63),
  ],
  [
    Offset(66.21, 37.21),
    Offset(83, 54),
    Offset(75.51, 61.49),
    Offset(75.51, 57.65),
    Offset(79.15, 54),
    Offset(62.37, 37.21),
  ],
];

const _light = Color(0xFFE9C58D);
const _gold = Color(0xFFD5AD70);
const _nightTop = Color(0xFF202832);
const _night = Color(0xFF10151C);

/// The icon of the app as phones show it, drawn in code for the shared
/// picture. Its colors are those of the icon in every look.
class AppIconBadge extends StatelessWidget {
  const AppIconBadge({required this.size, required this.border, super.key});

  final double size;

  /// A fine line that parts the icon from a dark background.
  final Color border;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _IconPainter(border));
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.border);

  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    // The icon shows this square of its 108 units.
    const view = Rect.fromLTWH(18, 18, 72, 72);
    canvas
      ..save()
      ..scale(size.width / view.width, size.height / view.height)
      ..translate(-view.left, -view.top);

    final plate = RRect.fromRectAndRadius(
      view.deflate(0.5),
      const Radius.circular(17),
    );
    canvas
      ..drawRRect(
        plate,
        Paint()
          ..shader = ui.Gradient.linear(view.topCenter, view.bottomCenter, [
            _nightTop,
            _night,
          ]),
      )
      ..drawRRect(
        plate,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = border,
      );

    final gold = ui.Gradient.linear(
      const Offset(54, 25),
      const Offset(54, 83),
      [_light, _gold],
    );
    final fill = Paint()..shader = gold;
    Paint line(double width, [StrokeCap cap = StrokeCap.butt]) => Paint()
      ..shader = gold
      ..style = PaintingStyle.stroke
      ..strokeCap = cap
      ..strokeWidth = width;
    for (final strip in _star) {
      canvas.drawPath(Path()..addPolygon(strip, true), fill);
    }
    const radius = Radius.circular(12.8);
    canvas
      ..drawPath(
        Path()
          ..moveTo(41.2, 60.4)
          ..arcToPoint(const Offset(59.27, 48.73), radius: radius)
          ..moveTo(65.67, 55.13)
          ..arcToPoint(const Offset(66.8, 60.4), radius: radius),
        line(2),
      )
      ..drawLine(
        const Offset(37.6, 60.4),
        const Offset(70.4, 60.4),
        line(1.6, StrokeCap.round),
      )
      ..drawCircle(const Offset(63.05, 51.35), 3.4, fill)
      ..restore();
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.border != border;
}
