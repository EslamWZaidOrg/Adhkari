import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/memorize/memorize_range.dart';
import 'package:adhkari/features/memorize/review_steps.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

final memoCardsProvider = StreamProvider<List<MemoCard>>(
  (ref) => ref.watch(databaseProvider).watchMemoCards(),
);

/// The passages of the Quran that are being memorized.
final quranMemoCardsProvider = StreamProvider<List<QuranMemoCard>>(
  (ref) => ref.watch(databaseProvider).watchQuranMemoCards(),
);

/// Where the reviews of [day] are made, adhkar and verses together, the one
/// that has waited longest first.
List<String> dueReviews(
  List<MemoCard> adhkar,
  List<QuranMemoCard> verses,
  ContentLibrary content,
  String day,
) {
  final due = [
    for (final c in adhkar)
      if (c.dueDay.compareTo(day) <= 0 && content.byId(c.dhikrId) != null)
        (c.dueDay, AppRoutes.memorizeDhikr(c.dhikrId)),
    for (final c in verses)
      if (c.dueDay.compareTo(day) <= 0)
        (c.dueDay, AppRoutes.memorizeVerses(c.surah, c.fromAyah, c.toAyah)),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, route) in due) route];
}

/// How many reviews are waiting today. Senior mode does not press.
final dueCountProvider = Provider<int>((ref) {
  if (ref.watch(settingsProvider.select((s) => s.seniorMode))) return 0;
  return dueReviews(
    ref.watch(memoCardsProvider).value ?? const [],
    ref.watch(quranMemoCardsProvider).value ?? const [],
    ref.watch(contentProvider),
    ref.watch(todayProvider),
  ).length;
});

/// What is being memorized: today's reviews, then what waits for its day.
class MemorizeView extends ConsumerWidget {
  const MemorizeView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final content = ref.watch(contentProvider);
    final today = ref.watch(todayProvider);
    final cards = [
      for (final c in ref.watch(memoCardsProvider).value ?? <MemoCard>[])
        if (content.byId(c.dhikrId) case final dhikr?) (c, dhikr),
    ];
    final verses = ref.watch(quranMemoCardsProvider).value ?? const [];
    // Only for the names of the surahs, so not before there is a passage.
    final quran = verses.isEmpty ? null : ref.watch(quranProvider).value;
    bool isDue(String day) => day.compareTo(today) <= 0;
    final due = cards.where((c) => isDue(c.$1.dueDay));
    final later = cards.where((c) => !isDue(c.$1.dueDay));
    final dueVerses = verses.where((c) => isDue(c.dueDay));
    final laterVerses = verses.where((c) => !isDue(c.dueDay));

    String dueOn(String day) =>
        l10n.dueOn(l10n.date(parseDayKey(day), settings));
    Widget tile((MemoCard, Dhikr) entry, {bool showDate = false}) => Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 12),
      child: DhikrTile(
        entry.$2,
        compact: true,
        subtitle: showDate ? dueOn(entry.$1.dueDay) : null,
        trailing: ReviewSteps(entry.$1.step),
        onTap: () => context.push(AppRoutes.memorizeDhikr(entry.$2.id)),
      ),
    );
    Widget passage(QuranMemoCard card, {bool showDate = false}) => Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 12),
      child: _PassageTile(
        card,
        quran: quran!,
        date: showDate ? dueOn(card.dueDay) : null,
      ),
    );
    void openLibrary() => context.go(AppRoutes.library);
    final bottomRoom = MediaQuery.paddingOf(context).bottom;
    final dueCount = due.length + dueVerses.length;

    return cards.isEmpty && verses.isEmpty
        ? _Welcome(onChoose: openLibrary)
        : ListView(
            padding: EdgeInsetsDirectional.fromSTEB(
              AppSpacing.screenMargin,
              AppSpacing.unit,
              AppSpacing.screenMargin,
              AppSpacing.unit * 4 + bottomRoom,
            ),
            children: [
              AppEntrance(
                child: _DueCard(
                  count: dueCount,
                  number: settings.number(dueCount),
                ),
              ),
              const SizedBox(height: 16),
              for (final entry in due) tile(entry),
              if (quran != null)
                for (final card in dueVerses) passage(card),
              if (later.isNotEmpty || laterVerses.isNotEmpty) ...[
                const SizedBox(height: 20),
                SectionHeader(l10n.learning),
                const SizedBox(height: AppSpacing.unit),
                for (final entry in later) tile(entry, showDate: true),
                if (quran != null)
                  for (final card in laterVerses) passage(card, showDate: true),
              ],
              const SizedBox(height: AppSpacing.unit),
              FilledButton(
                onPressed: () => unawaited(chooseQuranPassage(context)),
                child: Text(l10n.qhChooseSurah, textAlign: TextAlign.center),
              ),
              const SizedBox(height: AppSpacing.unit),
              OutlinedButton(
                onPressed: openLibrary,
                child: Text(l10n.chooseDhikr),
              ),
            ],
          );
  }
}

class _PassageTile extends ConsumerWidget {
  const _PassageTile(this.card, {required this.quran, this.date});

  final QuranMemoCard card;
  final QuranText quran;
  final String? date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final surah = quran.surah(card.surah);
    return AppCard(
      onTap: () => context.push(
        AppRoutes.memorizeVerses(card.surah, card.fromAyah, card.toAyah),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.quranSurahName(
              surahTitle(settings, surah.name, surah.latinName),
            ),
            style: theme.titleMedium,
          ),
          Text(
            l10n.versesOf(settings, card.fromAyah, card.toAyah),
            style: theme.bodyMedium,
          ),
          if (date != null) Text(date!, style: theme.bodySmall),
          const SizedBox(height: AppSpacing.unit),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: ReviewSteps(card.step),
          ),
        ],
      ),
    );
  }
}

/// The hero of the list: how many are waiting today.
class _DueCard extends StatelessWidget {
  const _DueCard({required this.count, required this.number});

  final int count;
  final String number;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    final large = MediaQuery.textScalerOf(context).scale(16) > 21;
    final mark = ProgressRing(
      value: 0,
      size: 72,
      stroke: 2,
      child: count == 0
          ? Icon(AppIcons.check, color: colors.gold, size: AppIconSize.feature)
          : Text(number, style: theme.displaySmall),
    );
    final texts = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: large
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.dueToday,
            textAlign: large ? TextAlign.center : null,
            style: theme.titleLarge,
          ),
        ),
        if (count == 0)
          Text(
            l10n.nothingDue,
            textAlign: large ? TextAlign.center : null,
            style: theme.bodySmall,
          ),
      ],
    );
    return AppCard(
      variant: AppCardVariant.hero,
      padding: const EdgeInsetsDirectional.all(20),
      child: MergeSemantics(
        child: large
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: mark),
                  const SizedBox(height: 12),
                  texts,
                ],
              )
            : Row(
                children: [
                  mark,
                  const SizedBox(width: 16),
                  Expanded(child: texts),
                ],
              ),
      ),
    );
  }
}

/// Shown before the first dhikr is added: what this is and how to begin.
class _Welcome extends StatelessWidget {
  const _Welcome({required this.onChoose});

  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding:
            const EdgeInsetsDirectional.all(AppSpacing.screenMargin) +
            EdgeInsetsDirectional.only(
              bottom: MediaQuery.paddingOf(context).bottom,
            ),
        child: AppEntrance(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const IconTile(AppIcons.memorize, size: 96),
              const SizedBox(height: 24),
              Text(
                l10n.memorizeEmpty,
                textAlign: TextAlign.center,
                style: theme.titleMedium,
              ),
              const SizedBox(height: 16),
              const GoldDivider(),
              const SizedBox(height: 16),
              Text(
                l10n.memorizeHowTo(l10n.addMemorize),
                textAlign: TextAlign.center,
                style: theme.bodyMedium?.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
              const SizedBox(height: 32),
              FilledButton(
                onPressed: () => unawaited(chooseQuranPassage(context)),
                child: Text(l10n.qhChooseSurah, textAlign: TextAlign.center),
              ),
              const SizedBox(height: AppSpacing.unit),
              OutlinedButton(
                onPressed: onChoose,
                child: Text(l10n.chooseDhikr),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
