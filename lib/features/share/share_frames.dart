import 'dart:math';
import 'dart:ui' as ui;

import 'package:adhkari/app/tokens.dart';
import 'package:material_ui/material_ui.dart';

/// How a picture is framed and where its ornament goes. None of them draws
/// anything behind the text column.
enum ShareFrameStyle { classic, ornate, hairline, arch, bands, corners, rays }

Paint shareStroke(Color color, double width) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..color = color;

Path shareDiamond(Offset c, double r) => Path()
  ..moveTo(c.dx, c.dy - r)
  ..lineTo(c.dx + r, c.dy)
  ..lineTo(c.dx, c.dy + r)
  ..lineTo(c.dx - r, c.dy)
  ..close();

/// Everything of a picture that is not text.
class ShareBackdrop extends StatelessWidget {
  const ShareBackdrop({
    required this.style,
    required this.colors,
    required this.story,
    super.key,
  });

  final ShareFrameStyle style;
  final AppColors colors;
  final bool story;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: _FramePainter(style: style, colors: colors, story: story),
  );
}

class _FramePainter extends CustomPainter {
  const _FramePainter({
    required this.style,
    required this.colors,
    required this.story,
  });

  final ShareFrameStyle style;
  final AppColors colors;
  final bool story;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    switch (style) {
      case ShareFrameStyle.classic || ShareFrameStyle.ornate:
        _classic(canvas, size);
      case ShareFrameStyle.hairline:
        _hairline(canvas, size);
      case ShareFrameStyle.arch:
        _arch(canvas, size);
      case ShareFrameStyle.bands:
        _bands(canvas, size);
      case ShareFrameStyle.corners:
        _corners(canvas, size);
      case ShareFrameStyle.rays:
        _rays(canvas, size);
    }
  }

  /// The background fading from [top] down to the color of the page.
  void _ground(Canvas canvas, Size size, Color top) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, size.height),
          [top, colors.background, colors.background],
          [0, 0.6, 1],
        ),
    );
  }

  /// A gold frame: an outer line with a ring at every corner, and a finer one
  /// inside it that bends around fine curves in the corners. Outside it, a
  /// quiet field of dots.
  void _classic(Canvas canvas, Size size) {
    final ornate = style == ShareFrameStyle.ornate;
    final margin = story
        ? const EdgeInsets.fromLTRB(56, 180, 56, 222)
        : const EdgeInsets.all(56);
    final outer = margin.deflateRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.background);
    final dot = Paint()..color = colors.gold.withValues(alpha: 0.22);
    for (var y = 18.0; y < size.height; y += 36) {
      for (var x = 18.0; x < size.width; x += 36) {
        canvas.drawCircle(Offset(x, y), 2.5, dot);
      }
    }
    final panel = Paint()
      ..shader = ui.Gradient.linear(
        outer.topCenter,
        outer.bottomCenter,
        [colors.elevated, colors.background, colors.background],
        [0, 0.55, 1],
      );
    canvas.drawRect(outer, panel);

    final notch = ornate ? 76.0 : 56.0;
    canvas.drawRect(outer, shareStroke(colors.gold, ornate ? 3 : 2));
    _inner(
      canvas,
      outer,
      inset: 14,
      notch: notch,
      paint: shareStroke(
        colors.gold.withValues(alpha: ornate ? 0.85 : 0.5),
        1.5,
      ),
    );
    if (ornate) {
      _inner(
        canvas,
        outer,
        inset: 24,
        notch: notch + 12,
        paint: shareStroke(colors.gold.withValues(alpha: 0.35), 1),
      );
    }

    for (final (point, angle) in [
      (outer.topLeft, 0.0),
      (outer.topRight, pi / 2),
      (outer.bottomRight, pi),
      (outer.bottomLeft, -pi / 2),
    ]) {
      _cornerCurves(canvas, point, angle, ornate: ornate);
      _ring(canvas, point, ornate ? 11 : 8);
    }
    if (ornate) {
      // Light rising from the middle of the top and the bottom line.
      for (final (point, angle) in [
        (outer.topCenter, pi),
        (outer.bottomCenter, 0.0),
      ]) {
        _fan(canvas, point, angle, sweep: pi, radius: 40, rays: 7);
      }
    }
  }

  /// Curves around a corner, opening into the page. [angle] turns the top left
  /// one to the other corners.
  void _cornerCurves(
    Canvas canvas,
    Offset corner,
    double angle, {
    required bool ornate,
  }) {
    final paint = shareStroke(colors.gold, 2);
    for (final radius
        in ornate ? const [30.0, 48.0, 62.0] : const [28.0, 44.0]) {
      canvas.drawArc(
        Rect.fromCircle(center: corner, radius: radius),
        angle,
        pi / 2,
        false,
        paint,
      );
    }
    final fill = Paint()..color = colors.goldBright;
    Offset at(double radius, double turn) =>
        corner + Offset(cos(angle + turn), sin(angle + turn)) * radius;
    if (ornate) {
      for (var i = 1; i < 6; i++) {
        canvas.drawLine(at(48, i * pi / 12), at(62, i * pi / 12), paint);
      }
    }
    canvas.drawCircle(at(ornate ? 17 : 16, pi / 4), ornate ? 5 : 4, fill);
  }

  /// A ring with a dot in it, over whatever line it stands on.
  void _ring(Canvas canvas, Offset center, double radius) {
    canvas
      ..drawCircle(center, radius, Paint()..color = colors.background)
      ..drawCircle(center, radius, shareStroke(colors.gold, 2))
      ..drawCircle(center, radius * 0.4, Paint()..color = colors.goldBright);
  }

  /// Fine rays of two lengths around [center], from [angle] through [sweep].
  void _fan(
    Canvas canvas,
    Offset center,
    double angle, {
    required double sweep,
    required double radius,
    required int rays,
  }) {
    final paint = shareStroke(colors.gold, 2)..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.42),
      angle,
      sweep,
      false,
      paint,
    );
    for (var i = 0; i < rays; i++) {
      final turn = angle + sweep * (i + 0.5) / rays;
      final way = Offset(cos(turn), sin(turn));
      canvas.drawLine(
        center + way * radius * 0.58,
        center + way * radius * (i.isEven ? 1 : 0.82),
        paint,
      );
    }
    canvas.drawCircle(
      center,
      radius * 0.14,
      Paint()..color = colors.goldBright,
    );
  }

  void _inner(
    Canvas canvas,
    Rect outer, {
    required double inset,
    required double notch,
    required Paint paint,
  }) {
    final r = outer.deflate(inset);
    // Each corner is a quarter circle around the corner of the outer frame.
    final reach = sqrt(notch * notch - inset * inset);
    final arc = Radius.circular(notch);
    final path = Path()
      ..moveTo(outer.left + reach, r.top)
      ..lineTo(outer.right - reach, r.top)
      ..arcToPoint(
        Offset(r.right, outer.top + reach),
        radius: arc,
        clockwise: false,
      )
      ..lineTo(r.right, outer.bottom - reach)
      ..arcToPoint(
        Offset(outer.right - reach, r.bottom),
        radius: arc,
        clockwise: false,
      )
      ..lineTo(outer.left + reach, r.bottom)
      ..arcToPoint(
        Offset(r.left, outer.bottom - reach),
        radius: arc,
        clockwise: false,
      )
      ..lineTo(r.left, outer.top + reach)
      ..arcToPoint(
        Offset(outer.left + reach, r.top),
        radius: arc,
        clockwise: false,
      )
      ..close();
    canvas.drawPath(path, paint);
  }

  /// White paper and one fine line.
  void _hairline(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.background);
    final margin = story
        ? const EdgeInsets.symmetric(horizontal: 56, vertical: 150)
        : const EdgeInsets.all(44);
    canvas.drawRect(
      margin.deflateRect(Offset.zero & size),
      shareStroke(colors.goldBright, 2),
    );
  }

  /// A pointed geometric arch over the whole picture, in a double line.
  void _arch(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.background);
    final lift = story ? 0.0 : -24.0;
    const left = 56.0;
    final right = size.width - left;
    final middle = size.width / 2;
    final spring = 340 + lift;
    final apex = 52 + lift;
    final bottom = size.height - (story ? 160 : 44);

    Path arch(double inset) {
      final l = left + inset;
      final r = right - inset;
      double y(double value) => value + lift + inset;
      return Path()
        ..moveTo(l, bottom - inset)
        ..lineTo(l, spring)
        ..cubicTo(l, y(180), l + 90, y(156), l + 244, y(142))
        ..cubicTo(l + 364, y(128), middle - 36, y(104), middle, y(52))
        ..cubicTo(middle + 36, y(104), r - 364, y(128), r - 244, y(142))
        ..cubicTo(r - 90, y(156), r, y(180), r, spring)
        ..lineTo(r, bottom - inset)
        ..close();
    }

    // Small diamonds in the wall around the arch.
    canvas.save();
    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addPath(arch(-12), Offset.zero),
    );
    final dot = Paint()..color = colors.gold.withValues(alpha: 0.3);
    for (var row = 0; row * 36 < size.height; row++) {
      for (var x = row.isEven ? 10.0 : 28.0; x < size.width; x += 36) {
        canvas.drawPath(shareDiamond(Offset(x, row * 36 + 10), 4), dot);
      }
    }
    canvas.restore();

    canvas
      ..drawPath(
        arch(0),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, apex),
            Offset(0, bottom),
            [colors.elevated, colors.background],
            [0, 0.55],
          ),
      )
      ..drawPath(arch(0), shareStroke(colors.gold, 3.5))
      ..drawPath(
        arch(16),
        shareStroke(colors.gold.withValues(alpha: 0.55), 1.5),
      );
    for (final point in [
      Offset(left, spring),
      Offset(right, spring),
      Offset(left, bottom),
      Offset(right, bottom),
    ]) {
      _ring(canvas, point, 14);
    }
    _fan(canvas, Offset(middle, apex), pi, sweep: pi, radius: 46, rays: 7);
    _ring(canvas, Offset(middle, apex), 12);
    final gem = Paint()..color = colors.goldBright;
    canvas
      ..drawPath(shareDiamond(Offset(middle, bottom), 16), gem)
      ..drawCircle(Offset(middle - 32, bottom), 4, gem)
      ..drawCircle(Offset(middle + 32, bottom), 4, gem);
  }

  /// An arcade of crossing pointed arches across the top and the bottom.
  void _bands(Canvas canvas, Size size) {
    _ground(canvas, size, colors.elevated);
    final height = story ? 116.0 : 64.0;
    final top = story ? 72.0 : 28.0;
    final bottom = size.height - (story ? 188 : 22 + height);
    for (final y in [top, bottom]) {
      _band(canvas, Rect.fromLTWH(0, y, size.width, height));
    }
  }

  void _band(Canvas canvas, Rect band) {
    canvas.drawRect(band, Paint()..color = colors.gold.withValues(alpha: 0.07));
    for (final (y, out) in [(band.top, -10.0), (band.bottom, 10.0)]) {
      canvas
        ..drawLine(
          Offset(0, y),
          Offset(band.right, y),
          shareStroke(colors.gold, 2.5),
        )
        ..drawLine(
          Offset(0, y + out),
          Offset(band.right, y + out),
          shareStroke(colors.gold.withValues(alpha: 0.4), 1.5),
        );
    }
    // Each arch is two steps wide, so that neighbours cross each other.
    final step = band.height * 0.5;
    final count = (band.width / step / 2).ceil() + 1;
    Path arch(double x, double half, double top) => Path()
      ..moveTo(x - half, band.bottom)
      ..quadraticBezierTo(
        x - half,
        band.top + top + half * 0.4,
        x,
        band.top + top,
      )
      ..quadraticBezierTo(
        x + half,
        band.top + top + half * 0.4,
        x + half,
        band.bottom,
      );
    final fill = Paint()..color = colors.goldBright;
    canvas.save();
    canvas.clipRect(band);
    for (var i = -count; i <= count; i++) {
      final x = band.center.dx + i * step;
      canvas
        ..drawPath(
          arch(x, step, band.height * 0.14),
          shareStroke(colors.gold, 2),
        )
        ..drawCircle(Offset(x, band.bottom - band.height * 0.2), 5, fill)
        ..drawCircle(
          Offset(x + step / 2, band.top + band.height * 0.16),
          3,
          fill,
        );
    }
    canvas.restore();
  }

  /// A fan of fine curves in every corner of a doubly framed page.
  void _corners(Canvas canvas, Size size) {
    _ground(canvas, size, colors.elevated);
    final outer = (Offset.zero & size).deflate(32);
    final inside = outer.deflate(12);
    final reach = story ? 184.0 : 104.0;
    final line = shareStroke(colors.gold, 2.5);
    final fine = shareStroke(colors.gold.withValues(alpha: 0.65), 1.5);
    final fill = Paint()..color = colors.goldBright;
    for (final (point, angle) in [
      (inside.topLeft, 0.0),
      (inside.topRight, pi / 2),
      (inside.bottomRight, pi),
      (inside.bottomLeft, -pi / 2),
    ]) {
      Offset at(double radius, double turn) =>
          point + Offset(cos(angle + turn), sin(angle + turn)) * radius;
      void arc(double radius, Paint paint) => canvas.drawArc(
        Rect.fromCircle(center: point, radius: radius),
        angle,
        pi / 2,
        paint.style == PaintingStyle.fill,
        paint,
      );
      arc(reach, Paint()..color = colors.gold.withValues(alpha: 0.09));
      arc(reach, line);
      arc(reach - 12, fine);
      arc(reach * 0.62, fine);
      arc(reach * 0.34, line);
      for (var i = 1; i < 9; i++) {
        canvas.drawLine(
          at(reach * 0.34, i * pi / 18),
          at(reach * 0.62, i * pi / 18),
          fine,
        );
      }
      for (var i = 0; i < 8; i++) {
        canvas.drawCircle(
          at(reach * 0.75, (i + 0.5) * pi / 16),
          story ? 5 : 3.5,
          fill,
        );
      }
      canvas.drawCircle(at(reach * 0.17, pi / 4), story ? 9 : 6, fill);
    }
    canvas
      ..drawRect(outer, line)
      ..drawRect(inside, fine);
  }

  /// A rounded double line, with light spreading from its top and its foot.
  void _rays(Canvas canvas, Size size) {
    _ground(canvas, size, colors.elevated);
    final outer = (Offset.zero & size).deflate(story ? 88 : 36);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(outer, const Radius.circular(44)),
        shareStroke(colors.goldBright, 3),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(outer.deflate(12), const Radius.circular(32)),
        shareStroke(colors.gold.withValues(alpha: 0.3), 1.5),
      );
    _fan(
      canvas,
      outer.topCenter,
      0,
      sweep: pi,
      radius: story ? 140 : 92,
      rays: 13,
    );
    _fan(
      canvas,
      outer.bottomCenter,
      pi,
      sweep: pi,
      radius: story ? 92 : 60,
      rays: 9,
    );
  }

  @override
  bool shouldRepaint(_FramePainter old) =>
      old.style != style || old.colors != colors || old.story != story;
}
