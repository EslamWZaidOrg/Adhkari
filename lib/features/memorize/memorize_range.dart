/// Choosing what to memorize, from the sheet of a verse.
library;

import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_memo.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/memorize/memorize_screen.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/features/quran/verse_actions.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

extension PassageLabels on AppLocalizations {
  /// "Verse 3", or "Verses 3 to 7".
  String versesOf(AppSettings settings, int from, int to) => from == to
      ? quranVerse(settings.number(from))
      : hifzRange(settings.number(from), settings.number(to));
}

/// Until which verse of [surah], from [from].
Future<void> showRangeSheet(BuildContext context, Surah surah, int from) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _RangeSheet(surah, from),
    );

/// A surah to memorize from its start, then until which verse.
Future<void> chooseQuranPassage(BuildContext context) async {
  final surah = await showModalBottomSheet<Surah>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const _SurahSheet(),
  );
  if (surah != null && context.mounted) {
    await showRangeSheet(context, surah, 1);
  }
}

class _SurahSheet extends ConsumerWidget {
  const _SurahSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final surahs = ref.watch(quranProvider).value?.surahs;
    if (surahs == null) {
      return const Center(child: CircularProgressIndicator());
    }
    // The short ones at the end of the mushaf first: they are learned first.
    return ListView.builder(
      itemCount: surahs.length,
      itemBuilder: (context, i) {
        final surah = surahs[surahs.length - 1 - i];
        return NavRow(
          title:
              '${settings.number(surah.number)}. '
              '${surahTitle(settings, surah.name, surah.latinName)}',
          onTap: () => Navigator.pop(context, surah),
        );
      },
    );
  }
}

class MemorizeVerseAction extends StatelessWidget {
  const MemorizeVerseAction(this.verse, {super.key});

  final QuranVerse verse;

  @override
  Widget build(BuildContext context) => NavRow(
    icon: AppIcons.memorize,
    title: AppLocalizations.of(context).hifzFromHere,
    trailing: const SizedBox.shrink(),
    onTap: () {
      // The sheet of the verse goes, and its context with it.
      final under = Navigator.of(context, rootNavigator: true).context;
      Navigator.pop(context);
      unawaited(showRangeSheet(under, verse.surah, verse.ref.ayah));
    },
  );
}

/// Until which verse.
class _RangeSheet extends ConsumerWidget {
  const _RangeSheet(this.surah, this.from);

  final Surah surah;
  final int from;

  Future<void> _choose(BuildContext context, WidgetRef ref, int to) async {
    final router = GoRouter.of(context);
    final db = ref.read(databaseProvider);
    final today = ref.read(todayProvider);
    // A passage that is there already keeps its reviews.
    final known =
        ref
            .read(quranMemoCardsProvider)
            .value
            ?.any(
              (c) =>
                  c.surah == surah.number &&
                  c.fromAyah == from &&
                  c.toAyah == to,
            ) ??
        false;
    Navigator.pop(context);
    // Kept from now on, so that leaving the screen does not lose it.
    if (!known) {
      await db.saveQuranMemoCard(
        surah.number,
        from,
        to,
        step: 0,
        dueDay: today,
      );
    }
    unawaited(
      router.push<void>(AppRoutes.memorizeVerses(surah.number, from, to)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    // Known before a choice is made, so that it does not start one over.
    ref.watch(quranMemoCardsProvider);
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenMargin,
        0,
        AppSpacing.screenMargin,
        AppSpacing.unit * 3,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.hifzUntilTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.unit * 2),
          Wrap(
            spacing: AppSpacing.unit,
            runSpacing: AppSpacing.unit,
            children: [
              for (final to in memoEnds(surah, from))
                ActionChip(
                  label: Text(l10n.quranVerse(settings.number(to))),
                  onPressed: () => unawaited(_choose(context, ref, to)),
                ),
              if (offersSurahEnd(surah, from))
                ActionChip(
                  label: Text(l10n.hifzToSurahEnd),
                  onPressed: () =>
                      unawaited(_choose(context, ref, surah.length)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
