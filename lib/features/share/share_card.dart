import 'dart:math';
import 'dart:ui' as ui;

import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/geometric_pattern.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:material_ui/material_ui.dart';

/// The shared picture is drawn at this size, one logical pixel to one pixel of
/// the PNG, whatever the phone is.
const double shareWidth = 1080;
const double storyHeight = 1920;

/// What a phone lays over the top and the bottom of a Status.
const double storySafeTop = 250;
const double storySafeBottom = 300;

/// The width of every text in the picture.
const double shareTextWidth = 848;

/// The smallest dhikr that can still be read in a Status. A longer text is
/// shared as a post, which grows with it.
const double storyMinFontSize = 40;
const double _storyMaxFontSize = 92;
const double _postMinFontSize = 44;
const double _postMaxFontSize = 80;

/// A post tries to stay within this height before its text stops shrinking.
const double _postPreferredHeight = 1350;
const double _postMinHeight = shareWidth;
const double _postPaddingTop = 156;
const double _postPaddingBottom = 122;
const double _footerGap = 56;

enum ShareFormat { story, post }

enum ShareLook {
  midnight(AppColors.dark),
  ivory(AppColors.light),
  emerald(AppColors.shareEmerald, ornate: true);

  const ShareLook(this.colors, {this.ornate = false});

  final AppColors colors;

  /// A heavier frame.
  final bool ornate;
}

/// The words of one picture. Every field is shown as it is given.
class ShareCardData {
  const ShareCardData({
    required this.dhikr,
    required this.appName,
    this.attribution = '',
    this.occasion,
    this.references = const [],
    this.repeatLabel,
    this.unreviewedLabel,
    this.site,
  });

  final Dhikr dhikr;
  final String appName;
  final String attribution;
  final String? occasion;
  final List<String> references;
  final String? repeatLabel;
  final String? unreviewedLabel;
  final String? site;
}

/// The largest size at which [data] fits a Status, or null when even the
/// smallest legible one is too big for it.
double? storyFontSize(ShareCardData data) {
  final room =
      storyHeight -
      storySafeTop -
      storySafeBottom -
      _footerGap -
      _footerHeight(data);
  return _largestFit(data, storyMinFontSize, _storyMaxFontSize, room);
}

double _postFontSize(ShareCardData data) {
  final room =
      _postPreferredHeight -
      _postPaddingTop -
      _postPaddingBottom -
      _footerGap -
      _footerHeight(data);
  return _largestFit(data, _postMinFontSize, _postMaxFontSize, room) ??
      _postMinFontSize;
}

double? _largestFit(ShareCardData data, double min, double max, double room) {
  for (var size = max; size >= min; size -= 2) {
    final blocks = _blocks(data, ShareLook.midnight, size);
    if (blocks.every((b) => b.fitsWidth) &&
        blocks.fold(0.0, (sum, b) => sum + b.height) <= room) {
      return size;
    }
  }
  return null;
}

/// A part of the picture whose height is known before it is laid out.
sealed class _Block {
  double get height;
  bool get fitsWidth => true;
  Widget build();
}

class _Gap extends _Block {
  _Gap(this.height);

  @override
  final double height;

  @override
  Widget build() => SizedBox(height: height);
}

/// A centered text, broken into lines of about the same length.
class _Words extends _Block {
  _Words(this.span, {this.direction = TextDirection.rtl, this.key}) {
    final painter = TextPainter(
      text: span,
      textAlign: TextAlign.center,
      textDirection: direction,
    )..layout(maxWidth: shareTextWidth);
    fitsWidth = painter.minIntrinsicWidth <= shareTextWidth;
    final lines = painter.computeLineMetrics().length;
    height = painter.height;
    var narrowest = shareTextWidth;
    if (lines == 1) {
      narrowest = min(shareTextWidth, painter.maxIntrinsicWidth + 2);
    } else if (fitsWidth) {
      // The narrowest column that needs no more lines.
      var low = max(painter.minIntrinsicWidth, shareTextWidth / 2);
      while (narrowest - low > 4) {
        final middle = (low + narrowest) / 2;
        painter.layout(maxWidth: middle);
        if (painter.computeLineMetrics().length > lines) {
          low = middle;
        } else {
          narrowest = middle;
        }
      }
      painter.layout(maxWidth: narrowest.ceilToDouble());
      height = painter.height;
    }
    width = narrowest.ceilToDouble();
    painter.dispose();
  }

  final TextSpan span;
  final TextDirection direction;
  final Key? key;
  late final double width;

  @override
  late double height;
  @override
  late final bool fitsWidth;

  @override
  Widget build() => SizedBox(
    width: width,
    height: height,
    // The same text, width and scale that were measured.
    child: RichText(
      key: key,
      text: span,
      textAlign: TextAlign.center,
      textDirection: direction,
    ),
  );
}

class _Divider extends _Block {
  _Divider(this.color);

  final Color color;

  @override
  double get height => 24;

  @override
  Widget build() =>
      CustomPaint(size: Size(360, height), painter: _DividerPainter(color));
}

class _Pill extends _Block {
  _Pill(String text, TextStyle style, this.border)
    : _words = _Words(TextSpan(text: text, style: style));

  final _Words _words;
  final Color border;

  @override
  double get height => _words.height + 16;

  @override
  Widget build() => Container(
    height: height,
    padding: const EdgeInsets.symmetric(horizontal: 36),
    decoration: ShapeDecoration(
      shape: StadiumBorder(side: BorderSide(color: border, width: 2)),
    ),
    child: Center(widthFactor: 1, child: _words.build()),
  );
}

TextStyle _ui(
  double size,
  Color color, [
  FontWeight weight = FontWeight.w400,
]) => TextStyle(
  fontFamily: AppFonts.ui,
  fontSize: size,
  fontWeight: weight,
  height: 1.6,
  letterSpacing: 0,
  color: color,
);

TextDirection _directionOf(String text) =>
    isArabic(text) ? TextDirection.rtl : TextDirection.ltr;

/// Everything above the footer. Nothing decorative is drawn behind it.
List<_Block> _blocks(ShareCardData data, ShareLook look, double fontSize) {
  final c = look.colors;
  final dhikr = data.dhikr;
  final occasion = data.occasion;
  final before = dhikr.textBefore;
  final attribution = data.attribution;
  return [
    if (occasion != null) ...[
      _Words(
        TextSpan(text: occasion, style: _ui(34, c.gold, FontWeight.w500)),
        direction: _directionOf(occasion),
      ),
      _Gap(48),
    ],
    if (before != null) ...[
      _Words(
        TextSpan(
          text: before,
          style: TextStyle(
            fontFamily: AppFonts.dhikr,
            fontSize: fontSize * 0.75,
            height: dhikrLineHeight,
            color: c.textSecondary,
          ),
        ),
      ),
      _Gap(fontSize * 0.45),
    ],
    _Words(
      TextSpan(
        style: TextStyle(
          fontFamily: dhikr.isQuran ? AppFonts.quran : AppFonts.dhikr,
          fontSize: fontSize,
          height: dhikr.isQuran ? 2.1 : dhikrLineHeight,
          color: c.text,
        ),
        children: [dhikrSpan(dhikr, numberColor: c.gold)],
      ),
      key: const ValueKey('shareDhikr'),
    ),
    _Gap(44),
    _Divider(c.goldBright),
    _Gap(32),
    if (attribution.isNotEmpty)
      _Words(
        TextSpan(
          text: attribution,
          // Some records cite page and number of many books.
          style: _ui(attribution.length > 90 ? 26 : 32, c.textSecondary),
        ),
        direction: _directionOf(attribution),
      ),
    if (data.references.isNotEmpty) _Gap(8),
    for (final reference in data.references)
      _Words(
        TextSpan(text: reference, style: _ui(28, c.textSecondary)),
        direction: _directionOf(reference),
      ),
    if (data.repeatLabel case final label?) ...[
      _Gap(32),
      _Pill(label, _ui(30, c.gold, FontWeight.w600), c.border),
    ],
    if (data.unreviewedLabel case final label?) ...[
      _Gap(20),
      _Pill(label, _ui(24, c.textSecondary), c.border),
    ],
  ];
}

List<_Block> _footer(ShareCardData data, ShareLook look) {
  final c = look.colors;
  return [
    _Mark(c.goldBright),
    _Gap(10),
    _Words(
      TextSpan(text: data.appName, style: _ui(34, c.gold, FontWeight.w600)),
      direction: _directionOf(data.appName),
    ),
    if (data.site case final site?)
      _Words(
        TextSpan(text: site, style: _ui(24, c.textSecondary)),
        direction: TextDirection.ltr,
      ),
  ];
}

double _footerHeight(ShareCardData data) =>
    _footer(data, ShareLook.midnight).fold(0, (sum, b) => sum + b.height);

class _Mark extends _Block {
  _Mark(this.color);

  final Color color;

  @override
  double get height => 36;

  @override
  Widget build() =>
      CustomPaint(size: Size.square(height), painter: _MarkPainter(color));
}

/// The picture itself. Its look depends only on [data], [look] and [format]:
/// not on the theme, the direction or the text size of the phone.
class ShareCard extends StatelessWidget {
  const ShareCard(
    this.data, {
    required this.look,
    required this.format,
    super.key,
  });

  final ShareCardData data;
  final ShareLook look;
  final ShareFormat format;

  @override
  Widget build(BuildContext context) {
    final story = format == ShareFormat.story;
    final fontSize = story
        ? storyFontSize(data) ?? storyMinFontSize
        : _postFontSize(data);
    Widget column(List<_Block> blocks) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [for (final b in blocks) b.build()],
    );
    final body = column(_blocks(data, look, fontSize));
    final footer = column(_footer(data, look));

    final content = story
        ? Padding(
            padding: const EdgeInsets.only(
              top: storySafeTop,
              bottom: storySafeBottom,
            ),
            child: Column(
              children: [
                Expanded(child: Center(child: body)),
                const SizedBox(height: _footerGap),
                footer,
              ],
            ),
          )
        : ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: shareWidth,
              minHeight: _postMinHeight,
            ),
            child: Padding(
              padding: const EdgeInsets.only(
                top: _postPaddingTop,
                bottom: _postPaddingBottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  body,
                  const SizedBox(height: _footerGap),
                  footer,
                ],
              ),
            ),
          );

    final c = look.colors;
    return Theme(
      data: ThemeData(extensions: [c]),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: SizedBox(
          width: shareWidth,
          height: story ? storyHeight : null,
          child: Stack(
            children: [
              Positioned.fill(
                child: ColoredBox(
                  color: c.background,
                  // Drawn at half size and enlarged, to suit the big canvas.
                  child: const FittedBox(
                    fit: BoxFit.cover,
                    clipBehavior: Clip.hardEdge,
                    child: SizedBox(
                      width: shareWidth / 2,
                      height: storyHeight / 2,
                      child: GeometricPattern(opacity: 0.09),
                    ),
                  ),
                ),
              ),
              // The frame also covers the lattice wherever text is written.
              Positioned.fill(
                child: CustomPaint(
                  painter: _FramePainter(
                    look: look,
                    margin: story
                        ? const EdgeInsets.fromLTRB(56, 180, 56, 222)
                        : const EdgeInsets.all(56),
                  ),
                ),
              ),
              content,
            ],
          ),
        ),
      ),
    );
  }
}

Paint _stroke(Color color, double width) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..color = color;

/// The gold frame: an outer line that ends in a rosette at every corner, and
/// a finer one inside it that bends around the rosettes.
class _FramePainter extends CustomPainter {
  const _FramePainter({required this.look, required this.margin});

  final ShareLook look;
  final EdgeInsets margin;

  @override
  void paint(Canvas canvas, Size size) {
    final c = look.colors;
    final ornate = look.ornate;
    final outer = margin.deflateRect(Offset.zero & size);
    final panel = Paint()
      ..shader = ui.Gradient.linear(
        outer.topCenter,
        outer.bottomCenter,
        [c.elevated, c.background, c.background],
        [0, 0.55, 1],
      );
    canvas.drawRect(outer, panel);

    final corner = ornate ? 48.0 : 32.0;
    canvas.drawRect(outer, _stroke(c.gold, ornate ? 3 : 2));
    _inner(
      canvas,
      outer,
      inset: 14,
      notch: corner + 16,
      paint: _stroke(c.gold.withValues(alpha: ornate ? 0.85 : 0.45), 1.5),
    );
    if (ornate) {
      _inner(
        canvas,
        outer,
        inset: 24,
        notch: corner + 28,
        paint: _stroke(c.gold.withValues(alpha: 0.35), 1),
      );
    }

    for (final point in [
      outer.topLeft,
      outer.topRight,
      outer.bottomLeft,
      outer.bottomRight,
    ]) {
      _rosette(canvas, point, corner);
    }
    if (ornate) {
      for (final point in [outer.topCenter, outer.bottomCenter]) {
        _rosette(canvas, point, 28);
      }
    }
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

  /// Two turned squares around a circle and a star, as in the medallion of the
  /// app.
  void _rosette(Canvas canvas, Offset center, double radius) {
    final c = look.colors;
    canvas
      ..drawPath(eightPointStar(center, radius), Paint()..color = c.background)
      ..drawPath(eightPointStar(center, radius), _stroke(c.gold, 2))
      ..drawCircle(center, radius * 0.56, _stroke(c.goldBright, 1.5))
      ..drawPath(
        eightPointStar(center, radius * 0.34),
        Paint()..color = c.goldBright,
      );
  }

  @override
  bool shouldRepaint(_FramePainter old) =>
      old.look != look || old.margin != margin;
}

class _DividerPainter extends CustomPainter {
  const _DividerPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    // The lines fade away from the star.
    for (final end in [0.0, size.width]) {
      final near = center.dx + (end == 0 ? -24 : 24);
      canvas.drawLine(
        Offset(near, center.dy),
        Offset(end, center.dy),
        _stroke(color, 2)
          ..shader = ui.Gradient.linear(Offset(near, 0), Offset(end, 0), [
            color,
            color.withValues(alpha: 0),
          ]),
      );
    }
    canvas.drawPath(eightPointStar(center, 11), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DividerPainter old) => old.color != color;
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 1;
    canvas
      ..drawPath(eightPointStar(center, radius), _stroke(color, 2))
      ..drawCircle(center, radius * 0.24, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.color != color;
}
