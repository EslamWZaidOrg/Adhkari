import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const _lineHeight = 2.2;

/// One surah, opened with the verse [anchor] at the top.
///
/// The verses are laid out in runs, built as they come near. The runs before
/// [anchor] grow upwards from it, so that a verse deep inside a long surah is
/// shown at once and exactly, without measuring what is above it.
class SurahView extends ConsumerStatefulWidget {
  const SurahView({
    required this.quran,
    required this.surah,
    required this.anchor,
    required this.fontSize,
    required this.byVerse,
    required this.bookmarks,
    required this.selected,
    required this.followed,
    required this.onTap,
    required this.onSurah,
    super.key,
  });

  final QuranText quran;
  final Surah surah;
  final int anchor;
  final double fontSize;

  /// Each verse on a line of its own.
  final bool byVerse;

  /// The bookmarks of this surah by verse.
  final Map<int, QuranBookmark> bookmarks;
  final int? selected;

  /// The verse being followed along, when it is of this surah.
  final int? followed;
  final ValueChanged<int> onTap;

  /// Moves to another surah.
  final ValueChanged<int> onSurah;

  @override
  ConsumerState<SurahView> createState() => SurahViewState();
}

class SurahViewState extends ConsumerState<SurahView> {
  final _center = GlobalKey();
  final _viewport = GlobalKey();
  final _controller = ScrollController();

  /// The runs that are built now, by their first verse.
  final _runs = <int, _RunState>{};

  /// The first verse that can be read at the top of the screen, or null before
  /// the first layout.
  int? topVerse() {
    final viewport = _viewport.currentContext?.findRenderObject() as RenderBox?;
    if (viewport == null || !viewport.attached) return null;
    final edge = viewport.localToGlobal(Offset.zero).dy;
    for (final from in _runs.keys.toList()..sort()) {
      final found = _runs[from]!.verseAt(edge);
      if (found != null) return found;
    }
    return null;
  }

  /// Brings [ayah] into view, without moving when it is all on the screen.
  /// False when it is too far to be built: the view is then opened there.
  bool show(int ayah) {
    final viewport = _viewport.currentContext?.findRenderObject() as RenderBox?;
    final run = _runs.values
        .where((r) => r.widget.from <= ayah && ayah <= r.widget.to)
        .firstOrNull;
    final verse = run?.rectOf(ayah);
    if (viewport == null || verse == null) return false;
    final screen = viewport.localToGlobal(Offset.zero) & viewport.size;
    if (verse.top >= screen.top && verse.bottom <= screen.bottom) return true;
    final position = _controller.position;
    final target = (position.pixels + verse.top - screen.top).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpTo(target);
    } else {
      unawaited(
        _controller.animateTo(
          target,
          duration: AppMotion.slow,
          curve: AppMotion.curve,
        ),
      );
    }
    return true;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surah = widget.surah;
    final anchor = widget.anchor.clamp(1, surah.length);
    final size = widget.byVerse ? 1 : 1200;
    final before = chunkVerses(surah, 1, anchor - 1, size: size);
    final after = chunkVerses(surah, anchor, surah.length, size: size);
    final header = _Header(
      surah,
      fontSize: widget.fontSize,
      onSurah: widget.onSurah,
    );
    final atStart = anchor == 1;

    Widget run((int, int) range) => Padding(
      key: ValueKey(range),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.screenMargin,
      ),
      child: _Run(this, from: range.$1, to: range.$2),
    );

    final bottom = MediaQuery.paddingOf(context).bottom;
    return CustomScrollView(
      key: _viewport,
      controller: _controller,
      center: _center,
      slivers: [
        SliverList.builder(
          itemCount: atStart ? 0 : before.length + 1,
          itemBuilder: (context, i) =>
              i == before.length ? header : run(before[before.length - 1 - i]),
        ),
        SliverList.builder(
          key: _center,
          itemCount: after.length + (atStart ? 2 : 1),
          itemBuilder: (context, i) {
            if (atStart && i == 0) return header;
            final at = atStart ? i - 1 : i;
            if (at < after.length) return run(after[at]);
            return Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                AppSpacing.screenMargin,
                AppSpacing.unit * 3,
                AppSpacing.screenMargin,
                AppSpacing.unit * 3 + bottom,
              ),
              child: surah.number == widget.quran.surahs.length
                  ? const GoldDivider()
                  : _SurahButton(
                      label: AppLocalizations.of(context).quranNext,
                      onTap: () => widget.onSurah(surah.number + 1),
                    ),
            );
          },
        ),
      ],
    );
  }
}

class _SurahButton extends StatelessWidget {
  const _SurahButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Center(
    child: OutlinedButton(
      onPressed: onTap,
      child: Text(label, textAlign: TextAlign.center),
    ),
  );
}

/// The name of the surah and, above its first verse, the basmala as the source
/// gives it.
class _Header extends ConsumerWidget {
  const _Header(this.surah, {required this.fontSize, required this.onSurah});

  final Surah surah;
  final double fontSize;
  final ValueChanged<int> onSurah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final bismillah = surah.bismillah;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenMargin,
        AppSpacing.unit,
        AppSpacing.screenMargin,
        AppSpacing.unit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (surah.number > 1)
            _SurahButton(
              label: l10n.quranPrevious,
              onTap: () => onSurah(surah.number - 1),
            ),
          const SizedBox(height: AppSpacing.unit * 2),
          Semantics(
            header: true,
            child: Text(
              l10n.quranSurahName(
                surahTitle(settings, surah.name, surah.latinName),
              ),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(color: context.colors.gold),
            ),
          ),
          const SizedBox(height: AppSpacing.unit),
          const GoldDivider(),
          if (bismillah != null)
            Text(
              bismillah,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              textScaler: dhikrScaler(context, fontSize),
              style: TextStyle(
                fontFamily: AppFonts.quran,
                fontSize: fontSize,
                height: _lineHeight,
              ),
            ),
        ],
      ),
    );
  }
}

/// Verses [from] to [to] as one paragraph.
class _Run extends StatefulWidget {
  const _Run(this.view, {required this.from, required this.to});

  final SurahViewState view;
  final int from;
  final int to;

  @override
  State<_Run> createState() => _RunState();
}

class _RunState extends State<_Run> {
  final _text = GlobalKey();
  final _taps = <int, TapGestureRecognizer>{};

  /// Where each verse ends in the text of the paragraph.
  var _ends = <int>[];

  @override
  void initState() {
    super.initState();
    widget.view._runs[widget.from] = this;
  }

  @override
  void dispose() {
    // Another run may have taken the place already.
    if (widget.view._runs[widget.from] == this) {
      widget.view._runs.remove(widget.from);
    }
    for (final tap in _taps.values) {
      tap.dispose();
    }
    super.dispose();
  }

  /// The verse at the global height [edge], or null when the run is above it.
  int? verseAt(double edge) {
    final box = _text.currentContext?.findRenderObject() as RenderParagraph?;
    if (box == null || !box.attached || !box.hasSize) return null;
    final top = box.localToGlobal(Offset.zero).dy;
    final style = box.text.style!;
    final line = box.textScaler.scale(style.fontSize!) * style.height!;
    // A line that is more than half gone is not read from.
    if (top + box.size.height < edge + line / 2) return null;
    if (top >= edge) return widget.from;
    final offset = box
        .getPositionForOffset(Offset(box.size.width - 1, edge - top + line / 2))
        .offset;
    final i = _ends.indexWhere((end) => offset < end);
    return i < 0 ? widget.to : widget.from + i;
  }

  /// Where verse [ayah] of this run is on the screen.
  Rect? rectOf(int ayah) {
    final box = _text.currentContext?.findRenderObject() as RenderParagraph?;
    if (box == null || !box.attached || !box.hasSize) return null;
    final i = ayah - widget.from;
    final boxes = box.getBoxesForSelection(
      TextSelection(
        baseOffset: i == 0 ? 0 : _ends[i - 1],
        extentOffset: _ends[i],
      ),
    );
    if (boxes.isEmpty) return null;
    return boxes
        .map((b) => b.toRect())
        .reduce((a, b) => a.expandToInclude(b))
        .shift(box.localToGlobal(Offset.zero));
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view.widget;
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final sajdas = view.quran.meta?.sajdas ?? const <VerseRef>{};
    final spans = <InlineSpan>[];
    final ends = <int>[];
    var length = 0;

    for (var ayah = widget.from; ayah <= widget.to; ayah++) {
      final tap = _taps[ayah] ??= TapGestureRecognizer();
      tap.onTap = () => widget.view.widget.onTap(ayah);
      final selected = view.selected == ayah || view.followed == ayah;
      final background = selected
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

      add(view.surah.verses[ayah - 1]);
      // The sign of the end of a verse, which encloses the digits after it.
      // It never starts a line.
      add(
        '\u00A0\u06DD${formatNumber(ayah, eastern: true)}',
        style: TextStyle(color: colors.gold),
        label: ' ${l10n.quranVerse('$ayah')} ',
      );
      if (view.bookmarks[ayah] case final bookmark?) {
        final color = BookmarkColor.at(bookmark.color);
        add(
          '\u00A0${String.fromCharCode(AppIcons.savedFill.codePoint)}',
          style: TextStyle(
            fontFamily: AppIcons.savedFill.fontFamily,
            fontSize: view.fontSize * 0.7,
            color: color.of(context),
          ),
          label: '${l10n.quranBookmarked(color.label(l10n))} ',
        );
      }
      if (sajdas.contains(view.surah.ref(ayah))) {
        add(
          '\u00A0${l10n.quranSajda}',
          style: TextStyle(
            fontFamily: AppFonts.ui,
            fontSize: view.fontSize * 0.5,
            color: colors.gold,
          ),
        );
      }
      if (ayah < widget.to) {
        spans.add(const TextSpan(text: ' '));
        length++;
      }
      ends.add(length);
    }
    _ends = ends;

    return RichText(
      key: _text,
      textDirection: TextDirection.rtl,
      textAlign: view.byVerse ? TextAlign.start : TextAlign.justify,
      textScaler: dhikrScaler(context, view.fontSize),
      text: TextSpan(
        style: TextStyle(
          fontFamily: AppFonts.quran,
          fontSize: view.fontSize,
          height: _lineHeight,
          color: colors.text,
        ),
        children: spans,
      ),
    );
  }
}
