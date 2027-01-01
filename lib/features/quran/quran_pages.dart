import 'dart:async';
import 'dart:math' as math;

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_reading.dart';
import 'package:adhkari/features/quran/verse_paragraph.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

// Measured with the font: with these three, 578 of the 604 pages fit a screen
// of 360 by 760 whole. Closer lines fit more, but their marks run together.
const _side = 12.0;
const _minimumSize = 18.0;

/// The line height of a page, as a part of the font size.
const quranPageLineHeight = 1.9;

/// The height under the text of a page, where its number stands.
const quranFootHeight = 48.0;

/// The pages of the Madinah mushaf, each with the verses it has there, turned
/// sideways like a book. It is our own typesetting, not the printed page.
class QuranPages extends StatefulWidget {
  const QuranPages({
    required this.style,
    required this.page,
    required this.title,
    required this.number,
    required this.shrink,
    required this.insets,
    required this.onPage,
    required this.onTap,
    this.top,
    this.end,
    this.endLine = '',
    super.key,
  });

  /// Its font size is the one the reader asked for.
  final VerseStyle style;

  /// The page it opens at, from 1.
  final int page;
  final String Function(Surah) title;
  final String Function(int) number;

  /// Whether the text may be made smaller to fit a page on the screen.
  final bool shrink;

  /// The parts of the screen the system covers, taken above the app bar, so
  /// that a page does not move when the bars come and go.
  final EdgeInsets insets;

  /// Another page is shown; true when the reader turned to it.
  final void Function(int page, {required bool turned}) onPage;

  /// A tap on the page.
  final VoidCallback onTap;

  /// The first verse of a surah to open at: when it starts further down its
  /// page, the page opens at its heading, and what is before it is above.
  final VerseRef? top;

  /// Where a reading of some minutes ends, and what the foot of its page says.
  final VerseRef? end;
  final String endLine;

  @override
  State<QuranPages> createState() => QuranPagesState();
}

class QuranPagesState extends State<QuranPages> {
  late final _controller = PageController(initialPage: widget.page - 1);
  final _registry = VerseRegistry();

  /// Forgotten once another page was shown: a page that is turned back to is
  /// an ordinary page.
  late VerseRef? _top = widget.top;

  /// The page being moved to by the app, not turned by hand.
  int? _moving;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Turns to the page of [verse] and brings it into view.
  void show(VerseRef verse) {
    final page = widget.style.quran.meta!.pageOf(verse);
    final now = (_controller.page ?? widget.page - 1).round() + 1;
    final animate = !MediaQuery.disableAnimationsOf(context);
    void reveal() => WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) _registry.show(verse, animate: animate);
      })
      ..scheduleFrame();
    if (page == now) {
      _registry.show(verse, animate: animate);
      return;
    }
    _moving = page;
    if (animate && (page - now).abs() == 1) {
      unawaited(
        _controller
            .animateToPage(
              page - 1,
              duration: AppMotion.slow,
              curve: AppMotion.curve,
            )
            .then((_) => reveal()),
      );
    } else {
      _controller.jumpToPage(page - 1);
      reveal();
    }
  }

  void _turned(int index) {
    final page = index + 1;
    if (page != widget.page) _top = null;
    final turned = _moving == null;
    if (page == _moving) _moving = null;
    widget.onPage(page, turned: turned);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    // A screen reader keeps the bars, and reads the page part by part.
    excludeFromSemantics: true,
    onTap: widget.onTap,
    // A book read from the right: the next page lies to the left, in both
    // languages.
    child: Directionality(
      textDirection: TextDirection.rtl,
      child: PageView.builder(
        controller: _controller,
        itemCount: widget.style.quran.meta!.pageStarts.length,
        onPageChanged: _turned,
        itemBuilder: (context, index) => _Page(this, index + 1),
      ),
    ),
  );
}

class _Page extends StatefulWidget {
  const _Page(this.pages, this.page);

  final QuranPagesState pages;
  final int page;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  /// The last fitting, which is not worked out again for a highlight.
  Object? _fittedFor;
  ({double size, bool fits})? _fitted;

  /// The height of the page with the text at [size].
  double _height(
    BuildContext context,
    List<VerseRun> runs,
    double size,
    double width,
  ) {
    final view = widget.pages.widget;
    final style = view.style.copyWith(fontSize: size);
    var height = 0.0;
    for (final run in runs) {
      if (run.from == 1) {
        final surah = style.quran.surah(run.surah);
        height += SurahHeading.heightOf(
          context,
          surah,
          view.title(surah),
          style,
          width,
        );
      }
      final painter = TextPainter(
        text: TextSpan(
          style: style.text(context),
          children: verseSpans(context, style, run).$1,
        ),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.justify,
        textScaler: style.scaler,
      )..layout(maxWidth: width);
      height += painter.height;
      painter.dispose();
    }
    return height;
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.pages.widget;
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final quiet = Theme.of(context).textTheme.labelMedium
        ?.copyWith(color: colors.textSecondary);
    // The parent reads it from the right; the words follow the language.
    final direction = Localizations.localeOf(context).languageCode == 'ar'
        ? TextDirection.rtl
        : TextDirection.ltr;
    final quran = view.style.quran;
    final runs = quran.runsOfPage(widget.page);
    final top = widget.pages._top;
    // The surah to open at, when it starts further down this page.
    final split = top == null
        ? 0
        : math.max(
            0,
            runs.indexWhere((r) => r.surah == top.surah && r.from == top.ayah),
          );
    final opened = runs[split];
    final juz = quran.meta!.juzOf(VerseRef(opened.surah, opened.from));
    final end = view.end;
    final ends =
        end != null &&
        runs.any(
          (run) =>
              run.surah == end.surah &&
              run.from <= end.ayah &&
              end.ayah <= run.to,
        );

    return Padding(
      padding: EdgeInsets.only(
        top: view.insets.top,
        bottom: view.insets.bottom,
      ),
      child: Column(
        children: [
          // As high as the bar that can lie over it.
          SizedBox(
            height: kToolbarHeight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: _side),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${view.title(quran.surah(opened.surah))} · '
                    '${l10n.quranJuzName(view.number(juz))}',
                    textDirection: direction,
                    style: quiet,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth - _side * 2;
                final room = constraints.maxHeight;
                final key = (
                  width,
                  room,
                  view.style.fontSize,
                  view.style.scaler,
                  view.shrink,
                  view.style.bookmarks.length,
                );
                if (key != _fittedFor) {
                  _fittedFor = key;
                  _fitted = pageSize(
                    wanted: view.style.fontSize,
                    minimum: _minimumSize,
                    room: room,
                    shrink: view.shrink,
                    height: (size) => _height(context, runs, size, width),
                  );
                }
                final style = view.style.copyWith(fontSize: _fitted!.size);
                List<Widget> blocks(List<VerseRun> runs) => [
                  for (final run in runs) ...[
                    if (run.from == 1)
                      SurahHeading(
                        quran.surah(run.surah),
                        title: view.title(quran.surah(run.surah)),
                        style: style,
                      ),
                    VerseParagraph(
                      key: ValueKey(run),
                      run: run,
                      style: style,
                      registry: widget.pages._registry,
                    ),
                  ],
                ];
                const padding = EdgeInsets.symmetric(horizontal: _side);
                Widget column(List<Widget> children) => SliverPadding(
                  padding: padding,
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: children,
                    ),
                  ),
                );
                if (split > 0) {
                  const center = ValueKey('surah');
                  return CustomScrollView(
                    center: center,
                    slivers: [
                      column(blocks(runs.sublist(0, split))),
                      SliverPadding(
                        key: center,
                        padding: EdgeInsets.zero,
                        sliver: column([
                          _Before(
                            view.title(quran.surah(runs[split - 1].surah)),
                            direction,
                          ),
                          ...blocks(runs.sublist(split)),
                        ]),
                      ),
                    ],
                  );
                }
                return SingleChildScrollView(
                  padding: padding,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: room),
                    child: Column(
                      // A short page stands in the middle.
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: blocks(runs),
                    ),
                  ),
                );
              },
            ),
          ),
          SizedBox(
            height: quranFootHeight,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  [
                    view.number(widget.page),
                    if (ends) view.endLine,
                  ].join(' · '),
                  textDirection: direction,
                  semanticsLabel: [
                    l10n.quranPage(view.number(widget.page)),
                    if (ends) view.endLine,
                  ].join(' · '),
                  style: quiet,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Says quietly that the page starts before the surah that was opened, and
/// goes there.
class _Before extends StatelessWidget {
  const _Before(this.surah, this.direction);

  final String surah;
  final TextDirection direction;

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: context.colors.textSecondary,
        textStyle: Theme.of(context).textTheme.labelMedium,
      ),
      icon: const Icon(AppIcons.collapse, size: AppIconSize.inline),
      label: Text(
        AppLocalizations.of(context).quranBeforeInPage(surah),
        textDirection: direction,
        textAlign: TextAlign.center,
      ),
      onPressed: () {
        final position = Scrollable.of(context).position;
        if (MediaQuery.disableAnimationsOf(context)) {
          position.jumpTo(position.minScrollExtent);
        } else {
          unawaited(
            position.animateTo(
              position.minScrollExtent,
              duration: AppMotion.slow,
              curve: AppMotion.curve,
            ),
          );
        }
      },
    ),
  );
}
