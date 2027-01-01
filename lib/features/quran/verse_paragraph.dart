import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// How the verses are drawn, the same for every paragraph of a reader.
class VerseStyle {
  const VerseStyle({
    required this.quran,
    required this.fontSize,
    required this.height,
    required this.scaler,
    required this.justify,
    required this.bookmarks,
    required this.marked,
    required this.onVerse,
    this.hold = false,
  });

  final QuranText quran;
  final double fontSize;

  /// The line height, as a part of the font size.
  final double height;
  final TextScaler scaler;
  final bool justify;
  final Map<VerseRef, QuranBookmark> bookmarks;

  /// The verses washed in gold.
  final Set<VerseRef> marked;
  final ValueChanged<VerseRef> onVerse;

  /// Whether a verse is chosen by pressing and holding it, where a tap means
  /// something else.
  final bool hold;

  VerseStyle copyWith({double? fontSize}) => VerseStyle(
    quran: quran,
    fontSize: fontSize ?? this.fontSize,
    height: height,
    scaler: scaler,
    justify: justify,
    bookmarks: bookmarks,
    marked: marked,
    onVerse: onVerse,
    hold: hold,
  );

  TextStyle text(BuildContext context) => TextStyle(
    fontFamily: AppFonts.quran,
    fontSize: fontSize,
    height: height,
    color: context.colors.text,
  );
}

/// The verses of [run] as the spans of one paragraph, each verse followed by
/// its sign, and where each ends in the text.
(List<InlineSpan>, List<int>) verseSpans(
  BuildContext context,
  VerseStyle style,
  VerseRun run, {
  GestureRecognizer? Function(int ayah)? recognizer,
}) {
  final l10n = AppLocalizations.of(context);
  final colors = context.colors;
  final sajdas = style.quran.meta?.sajdas ?? const <VerseRef>{};
  final surah = style.quran.surah(run.surah);
  final spans = <InlineSpan>[];
  final ends = <int>[];
  var length = 0;

  for (var ayah = run.from; ayah <= run.to; ayah++) {
    final ref = surah.ref(ayah);
    final tap = recognizer?.call(ayah);
    final background = style.marked.contains(ref)
        ? colors.goldBright.withValues(alpha: 0.18)
        : null;
    void add(String text, {TextStyle? style, String? label}) {
      spans.add(
        TextSpan(
          text: text,
          semanticsLabel: label,
          recognizer: tap,
          style: (style ?? const TextStyle()).copyWith(
            backgroundColor: background,
          ),
        ),
      );
      length += text.length;
    }

    add(surah.verses[ayah - 1]);
    // The sign of the end of a verse, which encloses the digits after it.
    // It never starts a line.
    add(
      '\u00A0\u06DD${formatNumber(ayah, eastern: true)}',
      style: TextStyle(color: colors.gold),
      label: ' ${l10n.quranVerse('$ayah')} ',
    );
    if (style.bookmarks[ref] case final bookmark?) {
      final color = BookmarkColor.at(bookmark.color);
      add(
        '\u00A0${String.fromCharCode(AppIcons.savedFill.codePoint)}',
        style: TextStyle(
          fontFamily: AppIcons.savedFill.fontFamily,
          fontSize: style.fontSize * 0.7,
          color: color.of(context),
        ),
        label: '${l10n.quranBookmarked(color.label(l10n))} ',
      );
    }
    if (sajdas.contains(ref)) {
      add(
        '\u00A0${l10n.quranSajda}',
        style: TextStyle(
          fontFamily: AppFonts.ui,
          fontSize: style.fontSize * 0.5,
          color: colors.gold,
        ),
      );
    }
    if (ayah < run.to) {
      spans.add(const TextSpan(text: ' '));
      length++;
    }
    ends.add(length);
  }
  return (spans, ends);
}

/// The paragraphs that are built now, to find a verse on the screen.
class VerseRegistry {
  final _built = <VerseParagraphState>{};

  Iterable<VerseParagraphState> get _inOrder => _built.toList()
    ..sort(
      (a, b) => a.widget.run.surah != b.widget.run.surah
          ? a.widget.run.surah - b.widget.run.surah
          : a.widget.run.from - b.widget.run.from,
    );

  /// The first and last verses that can be read between the global heights
  /// [top] and [bottom], or null before the first layout.
  (VerseRef, VerseRef)? visible(double top, double bottom) {
    VerseRef? first;
    VerseRef? last;
    for (final paragraph in _inOrder) {
      final found = paragraph.visible(top, bottom);
      if (found == null) continue;
      first ??= found.$1;
      last = found.$2;
    }
    return first == null ? null : (first, last!);
  }

  /// Scrolls whatever holds [verse] until it is in view. False when it is not
  /// built.
  bool show(VerseRef verse, {required bool animate}) {
    for (final paragraph in _built) {
      final run = paragraph.widget.run;
      if (run.surah == verse.surah &&
          run.from <= verse.ayah &&
          verse.ayah <= run.to) {
        return paragraph.show(verse.ayah, animate: animate);
      }
    }
    return false;
  }
}

/// Opens a verse for a screen reader only. Where verses are held, a finger's
/// tap means something else, and a long press on a span of text would be a
/// touch target far too small to be announced as one.
class _SpokenTap extends TapGestureRecognizer {
  @override
  bool isPointerAllowed(PointerDownEvent event) => false;
}

/// A run of verses as one paragraph.
class VerseParagraph extends StatefulWidget {
  const VerseParagraph({
    required this.run,
    required this.style,
    required this.registry,
    super.key,
  });

  final VerseRun run;
  final VerseStyle style;
  final VerseRegistry registry;

  @override
  State<VerseParagraph> createState() => VerseParagraphState();
}

class VerseParagraphState extends State<VerseParagraph> {
  final _text = GlobalKey();
  final _taps = <int, TapGestureRecognizer>{};

  /// Where each verse ends in the text of the paragraph.
  var _ends = <int>[];

  @override
  void initState() {
    super.initState();
    widget.registry._built.add(this);
  }

  @override
  void dispose() {
    widget.registry._built.remove(this);
    for (final tap in _taps.values) {
      tap.dispose();
    }
    super.dispose();
  }

  RenderParagraph? get _box {
    final box = _text.currentContext?.findRenderObject() as RenderParagraph?;
    return box == null || !box.attached || !box.hasSize ? null : box;
  }

  int _verseAt(RenderParagraph box, Offset at) {
    final offset = box.getPositionForOffset(at);
    final i = _ends.indexWhere((end) => offset.offset < end);
    return i < 0 ? widget.run.to : widget.run.from + i;
  }

  (VerseRef, VerseRef)? visible(double top, double bottom) {
    final box = _box;
    if (box == null) return null;
    final from = box.localToGlobal(Offset.zero).dy;
    final line =
        box.textScaler.scale(widget.style.fontSize) * widget.style.height;
    // A line that is more than half out of sight is not read.
    if (from + box.size.height < top + line / 2) return null;
    if (from + line / 2 > bottom) return null;
    final run = widget.run;
    // The start of a line is on the right.
    Offset start(double y) => Offset(box.size.width - 1, y);
    final first = from >= top
        ? run.from
        : _verseAt(box, start(top - from + line / 2));
    final last = from + box.size.height <= bottom
        ? run.to
        : _verseAt(box, start(bottom - from - line / 2));
    return (VerseRef(run.surah, first), VerseRef(run.surah, last));
  }

  bool show(int ayah, {required bool animate}) {
    final box = _box;
    if (box == null) return false;
    final i = ayah - widget.run.from;
    final boxes = box.getBoxesForSelection(
      TextSelection(
        baseOffset: i == 0 ? 0 : _ends[i - 1],
        extentOffset: _ends[i],
      ),
    );
    if (boxes.isEmpty) return false;
    _reveal(
      box,
      boxes.map((b) => b.toRect()).reduce((a, b) => a.expandToInclude(b)),
      animate: animate,
    );
    return true;
  }

  /// Scrolls only if part of the verse at [rect] is out of sight, and then
  /// brings its start to the top: a long verse is read from there.
  void _reveal(RenderBox box, Rect rect, {required bool animate}) {
    final position = Scrollable.of(
      _text.currentContext!,
      axis: Axis.vertical,
    ).position;
    final viewport = RenderAbstractViewport.of(box);
    final atTop = viewport.getOffsetToReveal(box, 0, rect: rect).offset;
    final atBottom = viewport.getOffsetToReveal(box, 1, rect: rect).offset;
    if (position.pixels <= atTop && position.pixels >= atBottom) return;
    final target = atTop.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (animate) {
      position
          .animateTo(target, duration: AppMotion.slow, curve: AppMotion.curve)
          .ignore();
    } else {
      position.jumpTo(target);
    }
  }

  TapGestureRecognizer _recognizer(int ayah) {
    final tap = _taps[ayah] ??= widget.style.hold
        ? _SpokenTap()
        : TapGestureRecognizer();
    return tap
      ..onTap = () => widget.style.onVerse(VerseRef(widget.run.surah, ayah));
  }

  void _held(LongPressStartDetails details) {
    final box = _box;
    if (box == null) return;
    final ayah = _verseAt(box, box.globalToLocal(details.globalPosition));
    widget.style.onVerse(VerseRef(widget.run.surah, ayah));
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style;
    final (spans, ends) = verseSpans(
      context,
      style,
      widget.run,
      recognizer: _recognizer,
    );
    _ends = ends;
    final text = RichText(
      key: _text,
      textDirection: TextDirection.rtl,
      textAlign: style.justify ? TextAlign.justify : TextAlign.start,
      textScaler: style.scaler,
      text: TextSpan(style: style.text(context), children: spans),
    );
    return !style.hold
        ? text
        : GestureDetector(
            excludeFromSemantics: true,
            onLongPressStart: _held,
            child: text,
          );
  }
}

/// The name of a surah where it starts and, under it, the basmala as the
/// source gives it.
class SurahHeading extends StatelessWidget {
  const SurahHeading(
    this.surah, {
    required this.title,
    required this.style,
    super.key,
  });

  final Surah surah;

  /// The name as the app says it.
  final String title;
  final VerseStyle style;

  static const _gap = AppSpacing.unit;
  static const _rule = 12.0;

  static TextStyle _name(BuildContext context, VerseStyle style) => TextStyle(
    fontFamily: AppFonts.ui,
    fontSize: style.fontSize * 0.75,
    fontWeight: FontWeight.w600,
    height: 1.6,
    color: context.colors.gold,
  );

  /// The height it takes at [width], for fitting a page.
  static double heightOf(
    BuildContext context,
    Surah surah,
    String title,
    VerseStyle style,
    double width,
  ) {
    double measure(String text, TextStyle textStyle) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: textStyle),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
        textScaler: style.scaler,
      )..layout(maxWidth: width);
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final bismillah = surah.bismillah;
    return _gap +
        measure(title, _name(context, style)) +
        _rule +
        (bismillah == null ? 0 : measure(bismillah, style.text(context)));
  }

  @override
  Widget build(BuildContext context) {
    final bismillah = surah.bismillah;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: _gap),
        Semantics(
          header: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            textScaler: style.scaler,
            style: _name(context, style),
          ),
        ),
        const SizedBox(
          height: _rule,
          child: Center(child: GoldDivider()),
        ),
        if (bismillah != null)
          Text(
            bismillah,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            textScaler: style.scaler,
            style: style.text(context),
          ),
      ],
    );
  }
}
