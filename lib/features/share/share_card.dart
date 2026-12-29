import 'dart:math';
import 'dart:ui' as ui;

import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/app_icon_badge.dart';
import 'package:adhkari/app/widgets/geometric_pattern.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/share/qr_plate.dart';
import 'package:adhkari/features/share/share_frames.dart';
import 'package:adhkari/features/share/share_split.dart';
import 'package:material_ui/material_ui.dart';

export 'package:adhkari/core/settings.dart' show ShareFormat;

/// The picture is drawn at this size, one logical pixel to one pixel of
/// the PNG, whatever the phone is.
const double shareWidth = 1080;
const double storyHeight = 1920;

/// What a phone lays over the top and the bottom of a Status.
const double storySafeTop = 250;
const double storySafeBottom = 300;

/// The width of every text in the picture.
const double shareTextWidth = 848;

/// The smallest dhikr that can still be read in a Status. A longer text is
/// shared as a series of pages or as a post, which grows with it.
const double storyMinFontSize = 40;
const double _storyMaxFontSize = 104;
const double _storyLargeFontSize = 120;
const double _seriesMaxFontSize = 72;
const double _postMinFontSize = 44;
const double _postMaxFontSize = 80;
const double _postLargeFontSize = 96;

/// The most pages of a series: WhatsApp is awkward with more pictures.
const int maxSharePages = 10;

/// A post tries to stay within this height before its text stops shrinking.
const double _postPreferredHeight = 1350;
const double _postMinHeight = shareWidth;
const double _postPaddingTop = 156;
const double _postPaddingBottom = 122;
const double _footerGap = 56;

enum ShareLook {
  // The first one is what is offered until another is picked.
  ivory(AppColors.light, ShareFrameStyle.classic),
  midnight(AppColors.dark, ShareFrameStyle.classic),
  emerald(AppColors.shareEmerald, ShareFrameStyle.ornate),
  plain(AppColors.sharePlain, ShareFrameStyle.hairline, large: true),
  maroon(AppColors.shareMaroon, ShareFrameStyle.arch, postHeadroom: 96),
  dusk(AppColors.shareDusk, ShareFrameStyle.bands, linkedFootroom: 40),
  sand(AppColors.shareSand, ShareFrameStyle.corners, linkedFootroom: 110);

  const ShareLook(
    this.colors,
    this.frame, {
    this.large = false,
    this.postHeadroom = 0,
    this.linkedFootroom = 0,
  });

  final AppColors colors;
  final ShareFrameStyle frame;

  /// Lets a short text grow larger.
  final bool large;

  /// More room above the text of a post, for the top of the frame.
  final double postHeadroom;

  /// More room under a post with a QR code, so that its plate stands clear of
  /// the frame.
  final double linkedFootroom;
}

/// The words of one dhikr in a picture. Every field is shown as it is given.
class ShareCardData {
  const ShareCardData({
    required this.dhikr,
    required this.appName,
    this.attribution = '',
    this.occasion,
    this.references = const [],
    this.repeatLabel,
    this.virtue,
    this.virtueLabel = '',
    this.translation,
    this.link,
    this.scanHint = '',
  });

  final Dhikr dhikr;
  final String appName;
  final String attribution;
  final String? occasion;
  final List<String> references;
  final String? repeatLabel;
  final String? virtue;
  final String virtueLabel;
  final String? translation;

  /// Drawn as a QR code beside the name of the app, with [scanHint] under it.
  final String? link;
  final String scanHint;

  ShareCardData withVirtue(String? virtue) => ShareCardData(
    dhikr: dhikr,
    appName: appName,
    attribution: attribution,
    occasion: occasion,
    references: references,
    repeatLabel: repeatLabel,
    virtue: virtue,
    virtueLabel: virtueLabel,
    translation: translation,
    link: link,
    scanHint: scanHint,
  );
}

/// Where a page starts and ends in one of the texts of a dhikr.
typedef ShareRange = ({int start, int end});

/// What one picture shows of the texts: all of each, or a part in a series.
class SharePage {
  const SharePage({this.text, this.translation, this.virtue});

  SharePage.whole(ShareCardData data)
    : text = (start: 0, end: data.dhikr.text.length),
      translation = data.translation == null
          ? null
          : (start: 0, end: data.translation!.length),
      virtue = data.virtue == null
          ? null
          : (start: 0, end: data.virtue!.length);

  final ShareRange? text;
  final ShareRange? translation;
  final ShareRange? virtue;
}

/// One picture to be drawn.
class ShareFrame {
  const ShareFrame(
    this.data,
    this.page,
    this.format,
    this.fontSize, {
    this.label,
  });

  final ShareCardData data;
  final SharePage page;
  final ShareFormat format;
  final double fontSize;

  /// "1 / 3" on the pages of a series.
  final String? label;

  ShareFrame numbered(String label) =>
      ShareFrame(data, page, format, fontSize, label: label);
}

/// The number of a page, as written on it.
String pageLabelOf(int page, int pages) =>
    '${formatNumber(page, eastern: true)} / '
    '${formatNumber(pages, eastern: true)}';

double _footerRoom(ShareCardData data, {required bool paged}) =>
    _footerHeight(data, paged ? pageLabelOf(1, 2) : null);

double _storyRoom(ShareCardData data, {required bool paged}) =>
    storyHeight -
    storySafeTop -
    storySafeBottom -
    _footerGap -
    _footerRoom(data, paged: paged);

/// The largest size at which all of [data] fits one Status, or null when even
/// the smallest legible one is too big for it. A [paged] picture also has its
/// number on it.
double? storyFontSize(
  ShareCardData data, {
  bool large = false,
  bool paged = false,
}) => _largestFit(
  data,
  storyMinFontSize,
  large ? _storyLargeFontSize : _storyMaxFontSize,
  _storyRoom(data, paged: paged),
);

double _postFontSize(ShareCardData data, {bool large = false}) {
  final room =
      _postPreferredHeight -
      _postPaddingTop -
      _postPaddingBottom -
      _footerGap -
      _footerRoom(data, paged: false);
  return _largestFit(
        data,
        _postMinFontSize,
        large ? _postLargeFontSize : _postMaxFontSize,
        room,
      ) ??
      _postMinFontSize;
}

double? _largestFit(ShareCardData data, double min, double max, double room) {
  final page = SharePage.whole(data);
  for (var size = max; size >= min; size -= 2) {
    final height = _pageHeight(data, page, size);
    if (height != null && height <= room) return size;
  }
  return null;
}

/// The height of a page above the footer, or null when a word is too wide.
double? _pageHeight(ShareCardData data, SharePage page, double size) {
  var height = 0.0;
  for (final block in _blocks(data, page, ShareLook.midnight, size)) {
    if (!block.fitsWidth) return null;
    height += block.height;
  }
  return height;
}

enum _Part { text, translation, virtue }

typedef _Piece = ({_Part part, int start, int end});

/// The pieces that pages are filled with, in the order they are read.
List<_Piece> _pieces(ShareCardData data, SplitTier tier) {
  List<_Piece> ranges(_Part part, List<String> texts) {
    var at = 0;
    return [
      for (final text in texts) (part: part, start: at, end: at += text.length),
    ];
  }

  return [
    ...ranges(_Part.text, splitDhikr(data.dhikr, tier)),
    if (data.translation case final t?)
      ...ranges(_Part.translation, splitPhrases(t, tier)),
    if (data.virtue case final v?)
      ...ranges(_Part.virtue, splitPhrases(v, tier)),
  ];
}

SharePage _pageOf(List<_Piece> pieces) {
  ShareRange? range(_Part part) {
    final own = pieces.where((p) => p.part == part);
    return own.isEmpty ? null : (start: own.first.start, end: own.last.end);
  }

  return SharePage(
    text: range(_Part.text),
    translation: range(_Part.translation),
    virtue: range(_Part.virtue),
  );
}

/// Fills one page after the other up to [room]. Null when a piece alone is too
/// big, or when it takes more than [maxSharePages].
List<SharePage>? _fill(
  ShareCardData data,
  List<_Piece> pieces,
  double size,
  double room,
) {
  final pages = <SharePage>[];
  var from = 0;
  while (from < pieces.length) {
    var to = from;
    while (to < pieces.length) {
      final height = _pageHeight(
        data,
        _pageOf(pieces.sublist(from, to + 1)),
        size,
      );
      if (height == null || height > room) break;
      to++;
    }
    if (to == from || pages.length == maxSharePages) return null;
    pages.add(_pageOf(pieces.sublist(from, to)));
    from = to;
  }
  return pages;
}

/// The pages of a Status series, as few as the places where the texts may be
/// cut allow, or null when there is no such way.
List<ShareFrame>? _series(ShareCardData data) {
  final room = _storyRoom(data, paged: true);
  final all = _pieces(data, SplitTier.values.last);
  final fewest = _fill(data, all, storyMinFontSize, room)?.length;
  if (fewest == null) return null;
  // The strongest places that need no more pages.
  final pieces = SplitTier.values
      .map((tier) => _pieces(data, tier))
      .firstWhere(
        (p) => _fill(data, p, storyMinFontSize, room)?.length == fewest,
      );
  var size = storyMinFontSize;
  for (var s = _seriesMaxFontSize; s > storyMinFontSize; s -= 4) {
    if (_fill(data, pieces, s, room)?.length == fewest) {
      size = s;
      break;
    }
  }
  // Pages of about the same height: the lowest ceiling with as many pages.
  var low = 0.0;
  var high = room;
  var pages = _fill(data, pieces, size, room)!;
  while (high - low > 24) {
    final middle = (low + high) / 2;
    final tried = _fill(data, pieces, size, middle);
    if (tried != null && tried.length == fewest) {
      pages = tried;
      high = middle;
    } else {
      low = middle;
    }
  }
  return [
    for (final (i, page) in pages.indexed)
      ShareFrame(
        data,
        page,
        ShareFormat.story,
        size,
        label: pageLabelOf(i + 1, pages.length),
      ),
  ];
}

/// The pictures of [data]: one, or for a Status the pages of a series. Null
/// when a text is too long for a Status and cannot be cut.
List<ShareFrame>? planShare(
  ShareCardData data,
  ShareFormat format, {
  bool large = false,
}) {
  ShareFrame whole(double size) =>
      ShareFrame(data, SharePage.whole(data), format, size);
  if (format == ShareFormat.post) {
    return [whole(_postFontSize(data, large: large))];
  }
  final size = storyFontSize(data, large: large);
  return size != null ? [whole(size)] : _series(data);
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
List<_Block> _blocks(
  ShareCardData data,
  SharePage page,
  ShareLook look,
  double fontSize,
) {
  final c = look.colors;
  final dhikr = data.dhikr;
  final occasion = data.occasion;
  final text = page.text;
  final before = text?.start == 0 ? dhikr.textBefore : null;
  final translation = page.translation;
  final virtue = page.virtue;
  final attribution = data.attribution;
  String cut(String whole, ShareRange range) =>
      whole.substring(range.start, range.end).trim();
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
    if (text != null)
      _Words(
        TextSpan(
          style: TextStyle(
            fontFamily: dhikr.isQuran ? AppFonts.quran : AppFonts.dhikr,
            fontSize: fontSize,
            height: dhikr.isQuran ? 2.1 : dhikrLineHeight,
            color: c.text,
          ),
          children: [
            dhikrSpan(
              dhikr,
              numberColor: c.gold,
              start: text.start,
              end: text.end,
            ),
          ],
        ),
        key: const ValueKey('shareDhikr'),
      ),
    if (translation != null) ...[
      if (text != null) _Gap(36),
      _Words(
        TextSpan(
          text: cut(data.translation!, translation),
          style: _ui(
            (fontSize * 0.55).clamp(30.0, 42.0),
            text == null ? c.text : c.textSecondary,
          ),
        ),
        direction: TextDirection.ltr,
        key: const ValueKey('shareTranslation'),
      ),
    ],
    // Nothing to divide when every detail is switched off.
    if ((text != null || translation != null) &&
        (attribution.isNotEmpty ||
            data.references.isNotEmpty ||
            data.repeatLabel != null ||
            virtue != null)) ...[
      _Gap(44),
      _Divider(c.goldBright),
      _Gap(32),
    ],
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
    if (virtue != null) ...[
      _Gap(40),
      _Words(
        TextSpan(
          text: data.virtueLabel,
          style: _ui(30, c.gold, FontWeight.w600),
        ),
        direction: _directionOf(data.virtueLabel),
      ),
      _Gap(8),
      _Words(
        TextSpan(
          text: cut(data.virtue!, virtue),
          style: isArabic(data.virtue!)
              ? TextStyle(
                  fontFamily: AppFonts.dhikr,
                  fontSize: (fontSize * 0.6).clamp(36.0, 44.0),
                  height: dhikrLineHeight,
                  color: c.textSecondary,
                )
              : _ui((fontSize * 0.5).clamp(30.0, 38.0), c.textSecondary),
        ),
        direction: _directionOf(data.virtue!),
        key: const ValueKey('shareVirtue'),
      ),
    ],
  ];
}

List<_Block> _footer(ShareCardData data, ShareLook look, String? pageLabel) {
  final c = look.colors;
  final pill = pageLabel == null
      ? null
      : _Pill(pageLabel, _ui(28, c.gold, FontWeight.w600), c.border);
  // Beside a QR code the number has room under the name.
  if (data.link case final link?) {
    return [_LinkedAppLine(data, link, c, pill)];
  }
  return [
    if (pill != null) ...[pill, _Gap(24)],
    _AppLine(data.appName, c),
  ];
}

double _footerHeight(ShareCardData data, String? pageLabel) => _footer(
  data,
  ShareLook.midnight,
  pageLabel,
).fold(0, (sum, b) => sum + b.height);

const double _appIcon = 88;

_Words _appName(String name, AppColors colors) => _Words(
  TextSpan(text: name, style: _ui(38, colors.gold, FontWeight.w600)),
  direction: _directionOf(name),
);

/// The icon of the app and its name, so that whoever gets the picture knows
/// where it comes from.
class _AppLine extends _Block {
  _AppLine(String name, this.colors) : _words = _appName(name, colors);

  final _Words _words;
  final AppColors colors;

  @override
  double get height => max(_appIcon, _words.height);

  @override
  Widget build() => SizedBox(
    height: height,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppIconBadge(size: _appIcon),
        const SizedBox(width: 20),
        _words.build(),
      ],
    ),
  );
}

/// The icon, the name with what to do, and the QR code as large as the icon.
/// The picture reads from the right, so the icon is on the right side.
class _LinkedAppLine extends _Block {
  _LinkedAppLine(ShareCardData data, String link, this.colors, this.pill)
    : _words = _Words(
        TextSpan(
          text: data.appName,
          style: _ui(46, colors.gold, FontWeight.w600),
        ),
        direction: _directionOf(data.appName),
      ),
      _hint = _Words(
        TextSpan(text: data.scanHint, style: _ui(30, colors.textSecondary)),
        direction: _directionOf(data.scanHint),
      ),
      _plate = QrPlate(
        link,
        border: colors.goldBright,
        key: const ValueKey('shareQr'),
      );

  final _Words _words;
  final _Words _hint;
  final _Pill? pill;
  final QrPlate _plate;
  final AppColors colors;

  @override
  double get height => max(
    _plate.side,
    _words.height + _hint.height + (pill == null ? 0 : pill!.height + 12),
  );

  @override
  Widget build() => SizedBox(
    width: shareTextWidth,
    height: height,
    child: Row(
      children: [
        AppIconBadge(size: _plate.side),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            // Never wider than its room, whatever the font does.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _words.build(),
                  _hint.build(),
                  if (pill case final pill?) ...[
                    const SizedBox(height: 12),
                    pill.build(),
                  ],
                ],
              ),
            ),
          ),
        ),
        _plate,
      ],
    ),
  );
}

/// The picture itself. Its look depends only on what it is given: not on the
/// theme, the direction or the text size of the phone.
class ShareCard extends StatelessWidget {
  const ShareCard(
    this.data, {
    required this.look,
    required this.format,
    this.frame,
    super.key,
  });

  /// The picture of a planned [frame].
  ShareCard.of(ShareFrame frame, {required ShareLook look, Key? key})
    : this(
        frame.data,
        look: look,
        format: frame.format,
        frame: frame,
        key: key,
      );

  final ShareCardData data;
  final ShareLook look;
  final ShareFormat format;

  /// Null to draw all of [data] at the size that suits it.
  final ShareFrame? frame;

  @override
  Widget build(BuildContext context) {
    final story = format == ShareFormat.story;
    final fontSize =
        frame?.fontSize ??
        (story
            ? storyFontSize(data, large: look.large) ?? storyMinFontSize
            : _postFontSize(data, large: look.large));
    final page = frame?.page ?? SharePage.whole(data);
    Widget column(List<_Block> blocks) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [for (final b in blocks) b.build()],
    );
    return ShareCanvas(
      look: look,
      format: format,
      linked: data.link != null,
      body: column(_blocks(data, page, look, fontSize)),
      footer: column(_footer(data, look, frame?.label)),
    );
  }
}

/// The page of a picture: the look, then [body] in the middle and [footer] at
/// the foot, clear of what a phone lays over a Status.
class ShareCanvas extends StatelessWidget {
  const ShareCanvas({
    required this.look,
    required this.format,
    required this.body,
    required this.footer,
    this.linked = false,
    super.key,
  });

  final ShareLook look;
  final ShareFormat format;
  final Widget body;
  final Widget footer;

  /// Whether [footer] holds a QR code.
  final bool linked;

  @override
  Widget build(BuildContext context) {
    final story = format == ShareFormat.story;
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
              padding: EdgeInsets.only(
                top: _postPaddingTop + look.postHeadroom,
                bottom: _postPaddingBottom + (linked ? look.linkedFootroom : 0),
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

    return Theme(
      data: ThemeData(extensions: [look.colors]),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: SizedBox(
          width: shareWidth,
          height: story ? storyHeight : null,
          child: Stack(
            children: [
              Positioned.fill(
                child: ShareBackdrop(
                  style: look.frame,
                  colors: look.colors,
                  story: story,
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
        shareStroke(color, 2)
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
