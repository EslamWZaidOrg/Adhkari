import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Two colors from one height to another, in the units of store/icon.svg.
typedef _Shade = (double, Color, double, Color);

const _Shade _gold = (48.27, Color(0xFFFFDC7C), 75.47, Color(0xFFD9992C));
const _Shade _navy = (48.34, Color(0xFF04396A), 73.14, Color(0xFF001A38));
const _Shade _ray = (28.27, Color(0xFFE8AC3E), 52.53, Color(0xFFB87818));
const _Shade _paper = (18, Color(0xFFFFF8E6), 90, Color(0xFFFDE6BD));
const _edge = Color(0xFFC98F2B);

/// The open book and its rays from the back to the front, in the coordinates of
/// store/icon.svg. Change both together.
final List<(_Shade, Path)> _mark = [
  (
    _gold,
    Path()
      ..moveTo(32.45, 49.89)
      ..lineTo(31.14, 50.74)
      ..lineTo(25.02, 68.8)
      ..cubicTo(34.78, 66.4, 45.63, 66.79, 54.0, 75.47)
      ..cubicTo(62.37, 66.79, 73.22, 66.4, 82.98, 68.8)
      ..lineTo(76.86, 50.74)
      ..lineTo(75.55, 49.89)
      ..lineTo(54.0, 62.91)
      ..close(),
  ),
  (
    _navy,
    Path()
      ..moveTo(32.61, 49.89)
      ..lineTo(31.37, 50.82)
      ..lineTo(26.33, 67.1)
      ..cubicTo(35.55, 64.08, 46.41, 64.46, 54.0, 73.14)
      ..cubicTo(61.59, 64.46, 72.44, 64.08, 81.67, 67.1)
      ..lineTo(76.63, 50.82)
      ..lineTo(75.39, 49.89)
      ..lineTo(54.0, 62.91)
      ..close(),
  ),
  (
    _gold,
    Path()
      ..moveTo(34.16, 48.34)
      ..lineTo(33.0, 49.04)
      ..lineTo(29.05, 63.61)
      ..cubicTo(37.88, 60.59, 47.18, 61.75, 54.0, 70.12)
      ..cubicTo(60.82, 61.75, 70.12, 60.59, 78.95, 63.61)
      ..lineTo(75.0, 49.04)
      ..lineTo(73.84, 48.34)
      ..cubicTo(63.14, 48.96, 55.4, 54.39, 54.0, 58.26)
      ..cubicTo(52.6, 54.39, 44.86, 48.96, 34.16, 48.34)
      ..close(),
  ),
  (
    _navy,
    Path()
      ..moveTo(34.16, 48.34)
      ..lineTo(31.37, 60.98)
      ..cubicTo(39.43, 58.65, 47.57, 60.59, 54.0, 68.34)
      ..cubicTo(60.43, 60.59, 68.57, 58.65, 76.63, 60.98)
      ..lineTo(73.84, 48.34)
      ..cubicTo(63.14, 48.96, 55.4, 54.39, 54.0, 58.26)
      ..cubicTo(52.6, 54.39, 44.86, 48.96, 34.16, 48.34)
      ..close(),
  ),
  (
    _ray,
    Path()
      ..moveTo(54.0, 28.27)
      ..cubicTo(53.36, 36.12, 52.55, 43.97, 54.0, 52.06)
      ..cubicTo(55.45, 43.97, 54.64, 36.12, 54.0, 28.27)
      ..close()
      ..moveTo(43.3, 33.39)
      ..cubicTo(45.51, 39.81, 47.56, 46.31, 51.75, 52.06)
      ..cubicTo(50.2, 45.11, 46.68, 39.29, 43.3, 33.39)
      ..close()
      ..moveTo(35.17, 38.58)
      ..cubicTo(39.56, 43.64, 43.84, 48.83, 49.81, 52.53)
      ..cubicTo(45.83, 46.74, 40.44, 42.72, 35.17, 38.58)
      ..close()
      ..moveTo(64.69, 33.39)
      ..cubicTo(61.32, 39.29, 57.8, 45.11, 56.25, 52.06)
      ..cubicTo(60.44, 46.31, 62.49, 39.81, 64.69, 33.39)
      ..close()
      ..moveTo(72.83, 38.58)
      ..cubicTo(67.56, 42.72, 62.17, 46.74, 58.19, 52.53)
      ..cubicTo(64.16, 48.83, 68.44, 43.64, 72.83, 38.58)
      ..close(),
  ),
];

/// The icon of the app as phones show it, drawn in code for the shared
/// picture. Its colors are the same in every look.
class AppIconBadge extends StatelessWidget {
  const AppIconBadge({required this.size, super.key});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const _IconPainter());
}

/// The open book of the icon alone, without its plate, on any background. The
/// mark fills the width of [size]; in the dark its navy turns to ivory, so that
/// it can be seen.
class AppMark extends StatelessWidget {
  const AppMark({required this.size, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(size, size * _MarkPainter.view.height / _MarkPainter.view.width),
    painter: _MarkPainter(
      dark: Theme.of(context).brightness == Brightness.dark,
    ),
  );
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter({required this.dark});

  /// What the book and its rays cover of the 108 units of the icon.
  static const view = Rect.fromLTWH(24.5, 28, 59, 48);
  static const _Shade _ivory = (48, Color(0xFFFFF8E6), 73, Color(0xFFF1DDB4));

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / view.width)
      ..translate(-view.left, -view.top);
    for (final (shade, path) in _mark) {
      canvas.drawPath(path, _shaded(dark && shade == _navy ? _ivory : shade));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.dark != dark;
}

Paint _shaded(_Shade shade) => Paint()
  ..shader = ui.Gradient.linear(Offset(54, shade.$1), Offset(54, shade.$3), [
    shade.$2,
    shade.$4,
  ]);

class _IconPainter extends CustomPainter {
  const _IconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // The icon shows this square of its 108 units.
    const view = Rect.fromLTWH(18, 18, 72, 72);
    canvas
      ..save()
      ..scale(size.width / view.width, size.height / view.height)
      ..translate(-view.left, -view.top);

    final plate = RRect.fromRectAndRadius(
      view.deflate(0.6),
      const Radius.circular(17),
    );
    canvas.drawRRect(plate, _shaded(_paper));
    for (final (shade, path) in _mark) {
      canvas.drawPath(path, _shaded(shade));
    }
    canvas
      ..drawRRect(
        plate,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = _edge,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_IconPainter old) => false;
}
