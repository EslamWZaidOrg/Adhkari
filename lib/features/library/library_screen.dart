import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_actions.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/memorize/memorize_screen.dart';
import 'package:adhkari/features/my_wird/my_wird_controller.dart';
import 'package:adhkari/features/session/session_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum _Filter { all, daily, occasions }

/// What people come to read and send on, shown before the other chapters.
const shareableChapters = [
  Chapter.best,
  Chapter.quranDuas,
  Chapter.istighfar,
  Chapter.duas,
  Chapter.dhikr,
  Chapter.hadiths,
];

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _query = TextEditingController();
  _Filter _filter = _Filter.all;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final searching = _query.text.trim().isNotEmpty;
    // Beside the title when there is room, on a line of its own when not.
    final below =
        hasLargeText(context) || MediaQuery.sizeOf(context).width < 340;
    // Back clears the search first.
    return PopScope(
      canPop: !searching,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(_query.clear);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.tabLibrary),
          actions: [
            if (!below)
              const Padding(
                padding: EdgeInsetsDirectional.only(
                  end: AppSpacing.screenMargin,
                ),
                child: _SavedButton(),
              ),
          ],
        ),
        body: Column(
          children: [
            if (below)
              const Padding(
                padding: EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.screenMargin,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: _SavedButton(),
                ),
              ),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.screenMargin,
                vertical: AppSpacing.unit,
              ),
              child: AppSearchField(
                controller: _query,
                hint: l10n.searchHint,
                clearTooltip: l10n.clearSearch,
                onChanged: (_) => setState(() {}),
              ),
            ),
            Expanded(
              child: searching
                  ? _Results(_query.text)
                  : _Browse(
                      filter: _filter,
                      onFilter: (filter) => setState(() => _filter = filter),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens the favorites and the memorization, with the reviews that wait.
class _SavedButton extends ConsumerWidget {
  const _SavedButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final due = ref.watch(dueCountProvider);
    final number = ref.watch(settingsProvider).number;
    return OutlinedButton(
      onPressed: () => context.push(AppRoutes.saved),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, AppSpacing.minTouchTarget),
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(AppIcons.saved, size: AppIconSize.inline),
          const SizedBox(width: 8),
          Flexible(child: Text(l10n.savedTitle)),
          // The reviews that wait, inside the button so nothing is cut off.
          if (due > 0) ...[
            const SizedBox(width: 8),
            Badge(
              backgroundColor: colors.gold,
              textColor: colors.onGold,
              label: Text(
                number(due),
                semanticsLabel: l10n.savedDue(number(due)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results(this.query);

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final found = ref.watch(contentProvider).search(query);
    if (found.isEmpty) {
      return SingleChildScrollView(
        padding: EdgeInsetsDirectional.only(
          bottom: MediaQuery.paddingOf(context).bottom,
        ),
        child: EmptyNote(
          AppLocalizations.of(context).noResults,
          icon: AppIcons.noResults,
        ),
      );
    }
    return DhikrList(found);
  }
}

/// A wird or a chapter as a card of the grid.
typedef _Entry = ({
  IconData icon,
  Widget? glyph,
  String title,
  String subtitle,
  VoidCallback? onTap,
});

class _Browse extends ConsumerWidget {
  const _Browse({required this.filter, required this.onFilter});

  final _Filter filter;
  final ValueChanged<_Filter> onFilter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final content = ref.watch(contentProvider);
    final settings = ref.watch(settingsProvider);
    final showMissing = ref.watch(showsUnreviewedProvider);
    final now = ref.watch(nowProvider);
    final current = content.available(settings.boundsAt(now).kindAt(now));

    _Entry wird(WirdKind kind) => (
      icon: AppIcons.wird(kind),
      glyph: null,
      title: l10n.wirdName(kind),
      subtitle: content.has(kind)
          ? l10n.wirdSize(settings.number(content.of(kind).length))
          : l10n.comingSoon,
      onTap: content.has(kind)
          ? () => context.push(AppRoutes.wird(kind))
          : null,
    );
    final wirds = [
      for (final kind in WirdKind.values)
        if (kind != current && (content.has(kind) || showMissing)) wird(kind),
    ];
    List<_Entry> entries(Iterable<Chapter> chapters) => [
      for (final chapter in chapters)
        if (content.inChapter(chapter).isNotEmpty)
          (
            icon: AppIcons.chapter(chapter),
            glyph: AppIcons.chapterGlyph(chapter),
            title: l10n.chapterName(chapter),
            subtitle: l10n.chapterSize(
              chapter,
              content.inChapter(chapter).length,
              settings,
            ),
            onTap: () => context.push(AppRoutes.chapter(chapter)),
          ),
    ];
    final mine = ref.watch(myWirdProvider);
    final myCounts = ref.watch(myWirdCountsProvider);
    final myCard = (
      icon: AppIcons.myWird,
      glyph: null,
      title: l10n.myWird,
      subtitle: mine == null || mine.isEmpty
          ? l10n.myWirdHint
          : [
              l10n.myWirdSize(mine.length, settings.number(mine.length)),
              if (myWirdDone(mine, myCounts) case final done when done > 0)
                l10n.wirdProgress(
                  settings.number(done),
                  settings.number(mine.length),
                ),
            ].join(' · '),
      onTap: () => context.push(AppRoutes.myWird),
    );
    final sections = [
      (l10n.shareableChapters, entries(shareableChapters)),
      (
        l10n.chapters,
        entries(Chapter.values.where((c) => !shareableChapters.contains(c))),
      ),
    ].where((s) => s.$2.isNotEmpty).toList();

    final labels = {
      _Filter.all: l10n.filterAll,
      _Filter.daily: l10n.filterDaily,
      _Filter.occasions: l10n.filterOccasions,
    };
    final showDaily = filter == _Filter.all || filter == _Filter.daily;
    final showOccasions = filter == _Filter.all || filter == _Filter.occasions;
    // Read outside the LayoutBuilder, whose context does not see it change.
    final bottomRoom = MediaQuery.paddingOf(context).bottom;

    return LayoutBuilder(
      builder: (context, constraints) {
        final large = MediaQuery.textScalerOf(context).scale(16) > 21;
        final twoColumns = !large && constraints.maxWidth >= 340;

        List<Widget> grid(List<_Entry> entries) => [
          for (var i = 0; i < entries.length; i += twoColumns ? 2 : 1)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 12),
              child: !twoColumns || i + 1 == entries.length
                  ? _SectionCard(entries[i], wide: !large)
                  : IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: _SectionCard(entries[i])),
                          const SizedBox(width: 12),
                          Expanded(child: _SectionCard(entries[i + 1])),
                        ],
                      ),
                    ),
            ),
        ];

        return ListView(
          padding: EdgeInsetsDirectional.fromSTEB(
            AppSpacing.screenMargin,
            AppSpacing.unit,
            AppSpacing.screenMargin,
            AppSpacing.unit * 4 + bottomRoom,
          ),
          children: [
            Wrap(
              spacing: AppSpacing.unit,
              runSpacing: AppSpacing.unit,
              children: [
                for (final MapEntry(key: value, value: label) in labels.entries)
                  ChoiceChip(
                    label: Text(label),
                    selected: value == filter,
                    onSelected: (_) => onFilter(value),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (showDaily) ...[
              if (current != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: 12),
                  child: AppEntrance(
                    child: _SectionCard(
                      wird(current),
                      hero: true,
                      label: l10n.libraryNow,
                      wide: !large,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: 12),
                child: AppEntrance(
                  index: 1,
                  child: _SectionCard(myCard, wide: !large),
                ),
              ),
              for (final (i, row) in grid(wirds).indexed)
                AppEntrance(index: i + 2, child: row),
            ],
            if (showOccasions)
              for (final (i, (title, cards)) in sections.indexed) ...[
                if (i > 0 || showDaily) const SizedBox(height: 20),
                SectionHeader(title),
                const SizedBox(height: AppSpacing.unit),
                ...grid(cards),
              ],
          ],
        );
      },
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard(
    this.entry, {
    this.wide = false,
    this.hero = false,
    this.label,
  });

  final _Entry entry;

  /// The icon beside the name instead of above it.
  final bool wide;
  final bool hero;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    final label = this.label;
    final icon = IconTile(entry.icon, glyph: entry.glyph, size: hero ? 56 : 44);
    final texts = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null)
          Text(label, style: theme.labelMedium?.copyWith(color: colors.gold)),
        Text(entry.title, style: hero ? theme.headlineSmall : theme.titleSmall),
        const SizedBox(height: 2),
        Text(entry.subtitle, style: theme.bodySmall),
      ],
    );
    return AppCard(
      variant: hero ? AppCardVariant.hero : AppCardVariant.plain,
      onTap: entry.onTap,
      padding: EdgeInsetsDirectional.all(hero ? 20 : 16),
      child: wide
          ? Row(
              children: [
                icon,
                const SizedBox(width: 16),
                Expanded(child: texts),
                if (entry.onTap != null)
                  Icon(
                    AppIcons.next,
                    size: AppIconSize.inline,
                    color: colors.textMuted,
                  ),
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [icon, const SizedBox(height: 14), texts],
            ),
    );
  }
}

/// All adhkar of one wird. Each opens the reading at its place.
class WirdListScreen extends ConsumerWidget {
  const WirdListScreen(this.kind, {super.key});

  final WirdKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final adhkar = ref.watch(contentProvider).of(kind);
    final counts = ref.watch(wirdCountsProvider(kind));
    final progress = ref.watch(wirdProgressProvider(kind));
    final read = adhkar.every((d) => (counts[d.id] ?? 0) >= d.repeat);
    // The reading after a prayer starts over once it was finished.
    final again = read && kind == WirdKind.afterPrayer;
    return Scaffold(
      appBar: AppBar(),
      body: DhikrList(
        adhkar,
        kind: kind,
        header: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(
              icon: AppIcons.wird(kind),
              name: l10n.wirdName(kind),
              count: l10n.wirdSize(
                ref.watch(settingsProvider).number(adhkar.length),
              ),
            ),
            // Once all of it is read, there is nothing to start.
            if (progress != null && (!read || again))
              FilledButton(
                onPressed: () => context.push(AppRoutes.session(kind)),
                child: Text(
                  progress.started && !again ? l10n.resume : l10n.start,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ChapterScreen extends ConsumerWidget {
  const ChapterScreen(this.chapter, {super.key});

  final Chapter chapter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final adhkar = ref.watch(contentProvider).inChapter(chapter);
    return Scaffold(
      appBar: AppBar(),
      body: DhikrList(
        adhkar,
        chapter: chapter,
        header: SectionTitle(
          icon: AppIcons.chapter(chapter),
          glyph: AppIcons.chapterGlyph(chapter),
          name: l10n.chapterName(chapter),
          count: l10n.chapterSize(
            chapter,
            adhkar.length,
            ref.watch(settingsProvider),
          ),
        ),
      ),
    );
  }
}

/// The calm head of a list of adhkar.
class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.icon,
    this.glyph,
    required this.name,
    required this.count,
  });

  final IconData icon;
  final Widget? glyph;
  final String name;
  final String count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      children: [
        IconTile(icon, glyph: glyph, size: 56),
        const SizedBox(height: 12),
        Semantics(
          header: true,
          child: Text(
            name,
            textAlign: TextAlign.center,
            style: theme.headlineSmall,
          ),
        ),
        Text(count, textAlign: TextAlign.center, style: theme.bodySmall),
        const SizedBox(height: 12),
        const GoldDivider(),
        const SizedBox(height: AppSpacing.unit),
      ],
    );
  }
}

class DhikrList extends StatelessWidget {
  const DhikrList(
    this.adhkar, {
    this.header,
    this.footer,
    this.chapter,
    this.kind,
    this.tile,
    super.key,
  });

  /// Builds the card at an index, in place of the usual one.
  final Widget Function(int)? tile;

  final List<Dhikr> adhkar;
  final Widget? header;

  /// Comes after the last card.
  final Widget? footer;

  /// Lets the reader turn through the other adhkar of the chapter.
  final Chapter? chapter;

  /// The wird that is listed: a card opens its reading.
  final WirdKind? kind;

  @override
  Widget build(BuildContext context) {
    final header = this.header;
    final extra = header == null ? 0 : 1;
    final ordered = chapter != null || kind != null;
    // The end of the list clears the system bar, or the dock on a tab.
    return SafeArea(
      top: false,
      bottom: false,
      child: ListView.separated(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screenMargin,
          AppSpacing.unit,
          AppSpacing.screenMargin,
          AppSpacing.unit * 4 + MediaQuery.paddingOf(context).bottom,
        ),
        itemCount: adhkar.length + extra + (footer == null ? 0 : 1),
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, i) => i < extra
            ? header!
            : i == adhkar.length + extra
            ? footer!
            : tile?.call(i - extra) ??
                  DhikrTile(
                    adhkar[i - extra],
                    chapter: chapter,
                    kind: kind,
                    position: ordered ? (i - extra + 1, adhkar.length) : null,
                  ),
      ),
    );
  }
}

/// A dhikr in a list: its whole text, over a bar that says how many times.
class DhikrTile extends ConsumerWidget {
  const DhikrTile(
    this.dhikr, {
    this.subtitle,
    this.trailing,
    this.onTap,
    this.chapter,
    this.kind,
    this.position,
    this.compact = false,
    this.tally,
    super.key,
  });

  /// The number of times and today's count in a wird of the user, whose card
  /// opens its reading.
  final ({int times, int count})? tally;

  final Dhikr dhikr;
  final Chapter? chapter;

  /// The wird of the list, for today's count and to open its reading.
  final WirdKind? kind;

  /// The place in the list and its length.
  final (int, int)? position;

  /// Only the beginning of the text, without the bar.
  final bool compact;

  /// Replaces the number of repeats of a [compact] tile.
  final String? subtitle;

  /// Sits at the end of the line of the subtitle of a [compact] tile.
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    final occasion = l10n.occasionOf(dhikr);
    final kind = this.kind;
    final open =
        onTap ??
        () => context.push(
          kind == null
              ? AppRoutes.dhikr(dhikr.id, chapter: chapter)
              : AppRoutes.session(kind, at: dhikr.id),
        );
    final heading = [
      if (occasion != null) ...[
        Text(
          occasion,
          textDirection: isArabic(occasion)
              ? TextDirection.rtl
              : TextDirection.ltr,
          style: theme.labelMedium?.copyWith(color: colors.gold),
        ),
        const SizedBox(height: 4),
      ],
    ];
    const padding = EdgeInsetsDirectional.fromSTEB(18, 14, 18, 14);

    if (!compact) {
      return AppCard(
        onTap: open,
        padding: EdgeInsetsDirectional.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: padding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...heading,
                  DhikrText(
                    dhikr,
                    // A little smaller than on the reading screen.
                    fontSize: settings.readingFontSize * 0.85,
                    align: TextAlign.start,
                  ),
                  if (namesVerses(dhikr)) ...[
                    const SizedBox(height: AppSpacing.unit),
                    DhikrNote(
                      [
                        for (final r in dhikr.quranRefs)
                          l10n.verseReference(r, settings.number),
                      ].join('\n'),
                      align: TextAlign.start,
                    ),
                  ],
                  // The card opens the reading, which shows all of it.
                  if (chapter == Chapter.best)
                    if (dhikr.shownVirtue case final virtue?) ...[
                      const SizedBox(height: AppSpacing.unit),
                      DhikrVirtue(virtue, maxLines: 3),
                    ],
                ],
              ),
            ),
            const Divider(height: 1),
            _TileBar(dhikr, kind: kind, position: position, tally: tally),
          ],
        ),
      );
    }

    final note =
        subtitle ??
        (dhikr.repeat > 1 ? l10n.timesOf(dhikr.repeat, settings) : null);
    final trailing = this.trailing;
    return AppCard(
      onTap: open,
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...heading,
          Text(
            dhikr.text.replaceAll('\n', ' '),
            textDirection: TextDirection.rtl,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: dhikr.isQuran ? AppFonts.quran : AppFonts.dhikr,
              fontSize: settings.seniorMode ? 24 : 20,
              height: dhikr.isQuran ? 2.3 : 2,
              color: colors.text,
            ),
          ),
          if (note == null && trailing != null) ...[
            const SizedBox(height: AppSpacing.unit),
            Align(alignment: AlignmentDirectional.centerEnd, child: trailing),
          ] else if (note != null) ...[
            const SizedBox(height: AppSpacing.unit),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.unit,
              runSpacing: AppSpacing.unit,
              children: [
                Text(note, style: theme.bodySmall),
                ?trailing,
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The foot of a card: the number of times, today's progress in a wird, the
/// place in the list and the share button. A hadith names who recorded it in
/// place of the times.
class _TileBar extends ConsumerWidget {
  const _TileBar(this.dhikr, {this.kind, this.position, this.tally});

  final ({int times, int count})? tally;
  final Dhikr dhikr;
  final WirdKind? kind;
  final (int, int)? position;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final number = settings.number;
    final colors = context.colors;
    final theme = Theme.of(context);
    final quiet = theme.textTheme.labelMedium?.copyWith(
      color: colors.textSecondary,
    );
    final kind = this.kind;
    final int count =
        tally?.count ??
        (kind == null
            ? 0
            : ref.watch(
                wirdCountsProvider(kind).select((c) => c[dhikr.id] ?? 0),
              ));
    final times = tally?.times ?? dhikr.repeat;
    final position = this.position;
    return Ink(
      decoration: BoxDecoration(
        // The surface that stands apart from the card in each theme.
        color: theme.brightness == Brightness.dark
            ? colors.elevated
            : colors.backgroundAlt,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(AppRadius.large - 1),
        ),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(18, 2, 6, 2),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(vertical: 6),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.unit * 2,
                  runSpacing: AppSpacing.unit / 2,
                  children: [
                    if (!dhikr.isCounted)
                      DhikrNote(
                        attributionFor(dhikr, settings),
                        align: TextAlign.start,
                      )
                    else
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpacing.unit * 2,
                        runSpacing: AppSpacing.unit / 2,
                        children: [
                          Text(
                            l10n.timesOf(times, settings),
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: colors.gold,
                            ),
                          ),
                          if (count >= times)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  AppIcons.checkCircle,
                                  size: AppIconSize.inline,
                                  color: colors.gold,
                                ),
                                const SizedBox(width: 4),
                                Text(l10n.done, style: quiet),
                              ],
                            )
                          else if (count > 0)
                            Text(
                              l10n.progressOf(number(count), number(times)),
                              style: quiet,
                            ),
                        ],
                      ),
                    if (position case (final at, final total))
                      Text(
                        '${number(at)} / ${number(total)}',
                        semanticsLabel: l10n.progressOf(
                          number(at),
                          number(total),
                        ),
                        style: quiet,
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.unit / 2),
            ShareButton(dhikr, color: colors.textSecondary),
          ],
        ),
      ),
    );
  }
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {this.icon, super.key});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final icon = this.icon;
    return Padding(
      padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            IconTile(icon, size: 80),
            const SizedBox(height: 16),
          ],
          Text(
            text,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
