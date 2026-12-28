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
import 'package:adhkari/features/dhikr/dhikr_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum _Filter { all, daily, occasions, favorites }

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
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabLibrary)),
      body: Column(
        children: [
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
        child: EmptyNote(
          AppLocalizations.of(context).noResults,
          icon: Icons.search_off,
        ),
      );
    }
    return DhikrList(found);
  }
}

/// A wird or a chapter as a card of the grid.
typedef _Entry = ({
  IconData icon,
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
    final favorites = ref.watch(favoritesProvider).value ?? const {};
    final now = ref.watch(nowProvider);
    final current = content.available(settings.boundsAt(now).kindAt(now));
    final saved = [
      for (final d in content.adhkar)
        if (favorites.contains(d.id)) d,
    ];

    _Entry wird(WirdKind kind) => (
      icon: AppIcons.wird(kind),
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
    final chapters = <_Entry>[
      for (final chapter in Chapter.values)
        if (content.inChapter(chapter).isNotEmpty)
          (
            icon: AppIcons.chapter(chapter),
            title: l10n.chapterName(chapter),
            subtitle: l10n.wirdSize(
              settings.number(content.inChapter(chapter).length),
            ),
            onTap: () => context.push(AppRoutes.chapter(chapter)),
          ),
    ];

    final labels = {
      _Filter.all: l10n.filterAll,
      _Filter.daily: l10n.filterDaily,
      _Filter.occasions: l10n.filterOccasions,
      _Filter.favorites: l10n.favorites,
    };
    final showDaily = filter == _Filter.all || filter == _Filter.daily;
    final showOccasions = filter == _Filter.all || filter == _Filter.occasions;
    final showFavorites =
        filter == _Filter.favorites ||
        (filter == _Filter.all && saved.isNotEmpty);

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
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.screenMargin,
            AppSpacing.unit,
            AppSpacing.screenMargin,
            AppSpacing.unit * 4,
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
              for (final (i, row) in grid(wirds).indexed)
                AppEntrance(index: i + 1, child: row),
            ],
            if (showOccasions && chapters.isNotEmpty) ...[
              if (showDaily) const SizedBox(height: 20),
              SectionHeader(l10n.chapters),
              const SizedBox(height: AppSpacing.unit),
              ...grid(chapters),
            ],
            if (showFavorites) ...[
              if (filter == _Filter.all) ...[
                const SizedBox(height: 20),
                SectionHeader(l10n.favorites),
                const SizedBox(height: AppSpacing.unit),
              ],
              if (saved.isEmpty)
                EmptyNote(l10n.favoritesEmpty, icon: Icons.star_border),
              for (final d in saved)
                Padding(
                  padding: const EdgeInsetsDirectional.only(bottom: 12),
                  child: DhikrTile(d),
                ),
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
    final icon = IconTile(entry.icon, size: hero ? 56 : 44);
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
                    Icons.chevron_right,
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

/// All adhkar of one section.
class WirdListScreen extends ConsumerWidget {
  const WirdListScreen(this.kind, {super.key});

  final WirdKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final adhkar = ref.watch(contentProvider).of(kind);
    return Scaffold(
      appBar: AppBar(),
      body: DhikrList(
        adhkar,
        header: _SectionTitle(
          icon: AppIcons.wird(kind),
          name: l10n.wirdName(kind),
          count: l10n.wirdSize(
            ref.watch(settingsProvider).number(adhkar.length),
          ),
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
        header: _SectionTitle(
          icon: AppIcons.chapter(chapter),
          name: l10n.chapterName(chapter),
          count: l10n.wirdSize(
            ref.watch(settingsProvider).number(adhkar.length),
          ),
        ),
      ),
    );
  }
}

/// The calm head of a list of adhkar.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.icon,
    required this.name,
    required this.count,
  });

  final IconData icon;
  final String name;
  final String count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      children: [
        IconTile(icon, size: 56),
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
  const DhikrList(this.adhkar, {this.header, this.chapter, super.key});

  final List<Dhikr> adhkar;
  final Widget? header;

  /// Lets the reader move on to the next dhikr of the chapter.
  final Chapter? chapter;

  @override
  Widget build(BuildContext context) {
    final header = this.header;
    final extra = header == null ? 0 : 1;
    return SafeArea(
      top: false,
      child: ListView.separated(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screenMargin,
          AppSpacing.unit,
          AppSpacing.screenMargin,
          AppSpacing.unit * 4,
        ),
        itemCount: adhkar.length + extra,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, i) => i < extra
            ? header!
            : DhikrTile(adhkar[i - extra], chapter: chapter),
      ),
    );
  }
}

class DhikrTile extends ConsumerWidget {
  const DhikrTile(
    this.dhikr, {
    this.subtitle,
    this.trailing,
    this.onTap,
    this.chapter,
    super.key,
  });

  final Dhikr dhikr;
  final Chapter? chapter;

  /// Replaces the number of repeats.
  final String? subtitle;

  /// Sits at the end of the line of the subtitle.
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    final occasion = l10n.occasionOf(dhikr);
    final note =
        subtitle ??
        (dhikr.repeat > 1
            ? l10n.repeatTimes(settings.number(dhikr.repeat))
            : null);
    final trailing = this.trailing;
    return AppCard(
      onTap:
          onTap ??
          () => context.push(AppRoutes.dhikr(dhikr.id, chapter: chapter)),
      padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
            StarMedallion(
              size: 112,
              child: Icon(icon, color: context.colors.gold),
            ),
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
