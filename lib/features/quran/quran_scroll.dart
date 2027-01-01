import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/features/quran/verse_paragraph.dart';
import 'package:material_ui/material_ui.dart';

/// The whole Quran in one scroll, opened with the verse [anchor] at the top.
///
/// Paragraphs are built as they come near. Those before [anchor] grow upwards
/// from it, so that a verse anywhere is shown at once and exactly, without
/// measuring what is above it.
class QuranScroll extends StatefulWidget {
  const QuranScroll({
    required this.style,
    required this.anchor,
    required this.byVerse,
    required this.title,
    super.key,
  });

  final VerseStyle style;
  final VerseRef anchor;

  /// Each verse on a line of its own.
  final bool byVerse;

  /// The heading of a surah.
  final String Function(Surah) title;

  @override
  State<QuranScroll> createState() => QuranScrollState();
}

class QuranScrollState extends State<QuranScroll> {
  final _center = GlobalKey();
  final _viewport = GlobalKey();
  final _registry = VerseRegistry();

  /// Surah headings and runs of verses, in order, and where [anchor] is.
  late final List<Object> _items;
  late final int _split;

  @override
  void initState() {
    super.initState();
    final quran = widget.style.quran;
    final anchor = widget.anchor;
    final runs = widget.byVerse
        ? [
            for (final s in quran.surahs)
              for (var ayah = 1; ayah <= s.length; ayah++)
                VerseRun(s.number, ayah, ayah),
          ]
        : quran.paragraphs;
    _items = [];
    var split = 0;
    for (final run in runs) {
      final here = run.surah == anchor.surah;
      if (run.from == 1) {
        // The first verse of a surah comes with its heading.
        if (here && anchor.ayah == 1) split = _items.length;
        _items.add(quran.surah(run.surah));
      }
      if (here && run.from < anchor.ayah && anchor.ayah <= run.to) {
        _items.add(VerseRun(run.surah, run.from, anchor.ayah - 1));
        split = _items.length;
        _items.add(VerseRun(run.surah, anchor.ayah, run.to));
        continue;
      }
      if (here && anchor.ayah > 1 && run.from == anchor.ayah) {
        split = _items.length;
      }
      _items.add(run);
    }
    _split = split;
  }

  /// The first and last verses that can be read now.
  (VerseRef, VerseRef)? visible() {
    final viewport = _viewport.currentContext?.findRenderObject() as RenderBox?;
    if (viewport == null || !viewport.attached) return null;
    final top = viewport.localToGlobal(Offset.zero).dy;
    return _registry.visible(top, top + viewport.size.height);
  }

  /// Brings [verse] into view. False when it is too far to be built: the view
  /// is then opened there.
  bool show(VerseRef verse) =>
      _registry.show(verse, animate: !MediaQuery.disableAnimationsOf(context));

  Widget _item(Object item) => Padding(
    padding: const EdgeInsetsDirectional.symmetric(
      horizontal: AppSpacing.screenMargin,
    ),
    child: switch (item) {
      final Surah surah => SurahHeading(
        surah,
        title: widget.title(surah),
        style: widget.style,
      ),
      _ => VerseParagraph(
        run: item as VerseRun,
        style: widget.style,
        registry: _registry,
      ),
    },
  );

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return CustomScrollView(
      key: _viewport,
      center: _center,
      slivers: [
        SliverList.builder(
          itemCount: _split,
          itemBuilder: (context, i) {
            final item = _items[_split - 1 - i];
            return KeyedSubtree(key: ValueKey(item), child: _item(item));
          },
        ),
        SliverList.builder(
          key: _center,
          itemCount: _items.length - _split,
          itemBuilder: (context, i) {
            final item = _items[_split + i];
            return KeyedSubtree(key: ValueKey(item), child: _item(item));
          },
        ),
        SliverToBoxAdapter(
          child: SizedBox(height: AppSpacing.unit * 3 + bottom),
        ),
      ],
    );
  }
}
