import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/khatma/khatma_card.dart';
import 'package:adhkari/features/library/library_screen.dart' show EmptyNote;
import 'package:adhkari/features/listen/listen_data.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/features/quran/quran_reader_screen.dart';
import 'package:adhkari/features/quran/quran_time.dart';
import 'package:adhkari/features/settings/choice_bar.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum _Index { surahs, juz, bookmarks }

/// With [visit], the place to continue from is kept until the reader stays.
void _read(BuildContext context, VerseRef ref, {bool visit = false}) =>
    context.push(AppRoutes.quranRead(ref, visit: visit));

/// The Quran tab: where the user stopped, the search and the index.
class QuranHomeScreen extends ConsumerStatefulWidget {
  const QuranHomeScreen({super.key});

  @override
  ConsumerState<QuranHomeScreen> createState() => _QuranHomeScreenState();
}

class _QuranHomeScreenState extends ConsumerState<QuranHomeScreen> {
  final _query = TextEditingController();
  _Index _index = _Index.surahs;

  /// The juz whose quarters are shown.
  int? _open;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final query = _query.text.trim();
    final searching = query.isNotEmpty;
    final loaded = ref.watch(quranProvider);
    final quran = loaded.value;
    const margin = EdgeInsetsDirectional.symmetric(
      horizontal: AppSpacing.screenMargin,
    );

    return PopScope(
      canPop: !searching,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(_query.clear);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.tabQuran),
          actions: [
            if (ref.watch(recitationsEnabledProvider))
              IconButton(
                tooltip: l10n.listenOpen,
                icon: const Icon(AppIcons.listen),
                onPressed: () => context.push(AppRoutes.listen),
              ),
          ],
        ),
        body: CustomScrollView(
          slivers: [
            // As many slivers while searching, so that the field keeps the
            // keyboard.
            SliverPadding(
              padding: margin,
              sliver: SliverToBoxAdapter(
                child: searching
                    ? const SizedBox.shrink()
                    : const Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _ContinueCard(),
                          KhatmaSection(),
                          QuranTimeChoices(),
                        ],
                      ),
              ),
            ),
            SliverPadding(
              padding: margin.add(
                const EdgeInsetsDirectional.symmetric(vertical: 12),
              ),
              sliver: SliverToBoxAdapter(
                child: AppSearchField(
                  controller: _query,
                  hint: l10n.quranSearchHint,
                  clearTooltip: l10n.clearSearch,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ),
            SliverPadding(
              padding: margin,
              sliver: SliverToBoxAdapter(
                child: searching
                    ? const SizedBox.shrink()
                    : ChoiceBar<_Index>(
                        choices: [
                          (
                            value: _Index.surahs,
                            label: l10n.quranSurahs,
                            icon: null,
                          ),
                          if (quran?.meta != null)
                            (
                              value: _Index.juz,
                              label: l10n.quranJuz,
                              icon: null,
                            ),
                          (
                            value: _Index.bookmarks,
                            label: l10n.quranBookmarks,
                            icon: null,
                          ),
                        ],
                        selected: _index,
                        onSelected: (index) => setState(() => _index = index),
                      ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsetsDirectional.fromSTEB(
                AppSpacing.screenMargin,
                12,
                AppSpacing.screenMargin,
                16 + MediaQuery.paddingOf(context).bottom,
              ),
              sliver: switch (loaded) {
                AsyncData(value: final quran) =>
                  searching
                      ? _Results(query)
                      : switch (_index) {
                          _Index.surahs => _surahs(quran.surahs),
                          _Index.juz => _juz(quran),
                          _Index.bookmarks => _Bookmarks(quran),
                        },
                AsyncError() => SliverToBoxAdapter(
                  child: EmptyNote(l10n.quranLoadError, icon: AppIcons.warning),
                ),
                _ => const SliverToBoxAdapter(
                  child: Center(child: CircularProgressIndicator()),
                ),
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _surahs(List<Surah> surahs) => SliverList.builder(
    itemCount: surahs.length,
    itemBuilder: (context, i) => _SurahRow(surahs[i]),
  );

  Widget _juz(QuranText quran) {
    final meta = quran.meta!;
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    // Eight quarters of a hizb to each juz.
    final perJuz = meta.quarterStarts.length ~/ meta.juzStarts.length;
    return SliverList.builder(
      itemCount: meta.juzStarts.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsetsDirectional.only(bottom: 12),
            child: OutlinedButton.icon(
              icon: const Icon(AppIcons.quran, size: AppIconSize.inline),
              label: Text(l10n.quranGoToPage, textAlign: TextAlign.center),
              onPressed: () async {
                final page = await showDialog<int>(
                  context: context,
                  builder: (_) => GoToPageDialog(meta.pageStarts.length),
                );
                if (page != null && context.mounted) {
                  _read(context, meta.pageStarts[page - 1]);
                }
              },
            ),
          );
        }
        final juz = i;
        final start = meta.juzStarts[juz - 1];
        final open = _open == juz;
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: 8),
          child: ListGroup(
            children: [
              NavRow(
                title: l10n.quranJuzName(settings.number(juz)),
                subtitle: l10n.verseIn(settings, quran, start),
                onTap: () => _read(context, start),
                trailing: IconButton(
                  tooltip: l10n.quranShowQuarters,
                  isSelected: open,
                  icon: Icon(open ? AppIcons.collapse : AppIcons.expand),
                  onPressed: () => setState(() => _open = open ? null : juz),
                ),
              ),
              if (open)
                for (var q = (juz - 1) * perJuz + 1; q <= juz * perJuz; q++)
                  NavRow(
                    title: l10n.hizbQuarter(settings, q),
                    subtitle: l10n.verseIn(
                      settings,
                      quran,
                      meta.quarterStarts[q - 1],
                    ),
                    onTap: () => _read(context, meta.quarterStarts[q - 1]),
                  ),
            ],
          ),
        );
      },
    );
  }
}

/// The one gold button: back to the verse where the reading stopped.
class _ContinueCard extends ConsumerWidget {
  const _ContinueCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final stored = ref.watch(quranPlaceProvider);
    // Not "start" for a moment and then the place.
    if (stored.isLoading) return const SizedBox.shrink();
    final place = stored.value;
    return AppCard(
      variant: AppCardVariant.hero,
      padding: const EdgeInsetsDirectional.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            place == null ? l10n.quranReadTitle : l10n.quranStoppedAt,
            style: theme.labelLarge?.copyWith(color: context.colors.gold),
          ),
          if (place != null) ...[
            Text(
              l10n.quranSurahName(
                surahTitle(settings, place.surahName, place.latinName),
              ),
              style: theme.headlineSmall,
            ),
            Text(
              l10n.quranVerse(settings.number(place.ref.ayah)),
              style: theme.bodyMedium,
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => _read(context, place?.ref ?? const VerseRef(1, 1)),
            child: Text(
              place == null ? l10n.quranStart : l10n.quranContinue,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

class _SurahRow extends ConsumerWidget {
  const _SurahRow(this.surah);

  final Surah surah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final english = settings.language == AppLanguage.english;
    final meccan = surah.meccan;
    return NavRow(
      title:
          '${settings.number(surah.number)}. '
          '${surahTitle(settings, surah.name, surah.latinName)}',
      subtitle: [
        l10n.quranSurahSize(surah.length, settings.number(surah.length)),
        if (meccan != null) meccan ? l10n.quranMeccan : l10n.quranMedinan,
        if (english && surah.meaning != null) surah.meaning!,
      ].join(' · '),
      onTap: () => _read(context, surah.ref(1)),
    );
  }
}

class _Bookmarks extends ConsumerWidget {
  const _Bookmarks(this.quran);

  final QuranText quran;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final marks =
        ref.watch(quranBookmarksProvider).value ?? const <QuranBookmark>[];
    if (marks.isEmpty) {
      return SliverToBoxAdapter(
        child: EmptyNote(l10n.quranNoBookmarks, icon: AppIcons.saved),
      );
    }
    return SliverList.builder(
      itemCount: marks.length,
      itemBuilder: (context, i) {
        final mark = marks[i];
        final verse = VerseRef(mark.surah, mark.ayah);
        final color = BookmarkColor.at(mark.color);
        return Row(
          children: [
            ExcludeSemantics(
              child: Icon(AppIcons.savedFill, color: color.of(context)),
            ),
            Expanded(
              child: NavRow(
                title: l10n.verseIn(settings, quran, verse),
                subtitle: [
                  l10n.quranBookmarked(color.label(l10n)),
                  ?mark.note,
                ].join(' · '),
                trailing: const SizedBox.shrink(),
                onTap: () => _read(context, verse, visit: true),
              ),
            ),
            IconButton(
              tooltip: l10n.quranRemoveBookmark,
              icon: const Icon(AppIcons.trash),
              onPressed: () => ref
                  .read(databaseProvider)
                  .removeQuranBookmark(mark.surah, mark.ayah)
                  .ignore(),
            ),
          ],
        );
      },
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results(this.query);

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final search = ref.watch(quranSearchProvider).value;
    if (search == null) {
      return const SliverToBoxAdapter(
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final found = search.find(query);
    final quran = search.quran;
    if (found.isEmpty) {
      return SliverToBoxAdapter(
        child: EmptyNote(l10n.noResults, icon: AppIcons.noResults),
      );
    }
    final goTo = found.goTo;
    final count = found.verses.length;
    final head = [
      if (goTo != null)
        NavRow(
          title: l10n.quranGoToVerse,
          subtitle: l10n.verseIn(settings, quran, goTo),
          onTap: () => _read(context, goTo, visit: true),
        ),
      for (final surah in found.surahs) _SurahRow(surah),
      if (count > 0)
        SectionHeader(l10n.quranResults(count, settings.number(count))),
    ];
    return SliverList.builder(
      itemCount: head.length + count,
      itemBuilder: (context, i) {
        if (i < head.length) return head[i];
        final verse = found.verses[i - head.length];
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: 8),
          child: AppCard(
            onTap: () => _read(context, verse, visit: true),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  quran.verse(verse),
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(
                    fontFamily: AppFonts.quran,
                    fontSize: 20,
                    height: 2.2,
                  ),
                ),
                Text(
                  l10n.verseIn(settings, quran, verse),
                  style: theme.bodySmall,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
