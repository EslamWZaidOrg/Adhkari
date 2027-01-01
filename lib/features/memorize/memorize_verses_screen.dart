import 'dart:async';
import 'dart:math';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_memo.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/recitation.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/listen/listen_data.dart';
import 'package:adhkari/features/listen/listen_parts.dart';
import 'package:adhkari/features/listen/player_sheet.dart';
import 'package:adhkari/features/listen/recitation_controller.dart';
import 'package:adhkari/features/memorize/memorize_parts.dart';
import 'package:adhkari/features/memorize/memorize_range.dart';
import 'package:adhkari/features/memorize/memorize_screen.dart';
import 'package:adhkari/features/memorize/review_schedule.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

const _lineHeight = 2.2;

/// Memorizing the verses [from] to [to]: first each verse, then all of them
/// together, which is where the recall is rated.
class MemorizeVersesScreen extends ConsumerStatefulWidget {
  const MemorizeVersesScreen({
    required this.surah,
    required this.from,
    required this.to,
    super.key,
  });

  final int surah;
  final int from;
  final int to;

  @override
  ConsumerState<MemorizeVersesScreen> createState() =>
      _MemorizeVersesScreenState();
}

class _MemorizeVersesScreenState extends ConsumerState<MemorizeVersesScreen> {
  HidingLevel _level = HidingLevel.none;

  /// The revealed words, by verse and place.
  final _revealed = <(int, int)>{};

  /// The verse worked on, from 0. The number of verses stands for all of them
  /// together. Null until it is chosen here: a review starts with all.
  int? _part;

  /// A second tap would pop the screen behind this one too.
  bool _rated = false;

  void _show({HidingLevel? level, int? part}) => setState(() {
    _level = level ?? _level;
    _part = part ?? _part;
    _revealed.clear();
  });

  Future<void> _rate(int from, int to, int step, {required bool easy}) async {
    if (_rated) return;
    _rated = true;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final leave = _leaver();
    final review = nextReview(
      step: step,
      easy: easy,
      today: ref.read(todayProvider),
    );
    await ref
        .read(databaseProvider)
        .saveQuranMemoCard(
          widget.surah,
          from,
          to,
          step: review.step,
          dueDay: review.dueDay,
        );
    final date = l10n.date(
      parseDayKey(review.dueDay),
      ref.read(settingsProvider),
    );
    messenger.showSnackBar(SnackBar(content: Text(l10n.reviewSaved(date))));
    leave();
  }

  /// Back to where it was opened from, or to the list after a bare link.
  VoidCallback _leaver() {
    final router = GoRouter.of(context);
    return () => router.canPop() ? router.pop() : router.go(AppRoutes.memorize);
  }

  Future<void> _remove(int from, int to) async {
    final leave = _leaver();
    await ref
        .read(databaseProvider)
        .removeQuranMemoCard(widget.surah, from, to);
    leave();
  }

  /// "Memorize with me" of listening, over what is shown. A reading whose
  /// verses are not timed gets the panel, which says so.
  Future<void> _listen(Surah surah, int from, int to) async {
    final catalog = await ref.read(recitationCatalogProvider.future);
    final prefs = await readRecitationPrefs(ref.read(databaseProvider));
    if (!mounted) return;
    if (!(catalog.byId(prefs.reading) ?? catalog.fallback).timed) {
      await showListenSheet<void>(
        context,
        RepeatPanel(surah, from: from, to: to),
      );
      return;
    }
    await ref
        .read(recitationProvider.notifier)
        .start(
          surah: surah.number,
          plan: RepeatPlan(
            from: from,
            to: to,
            verseTimes: 3,
            rangeTimes: 1,
            pause: true,
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final quran = ref.watch(quranProvider);
    final cards = ref.watch(quranMemoCardsProvider).value;
    final text = quran.value;
    if (text == null || cards == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.tabMemorize)),
        body: Center(
          child: quran.hasError
              ? Text(l10n.quranLoadError)
              : const CircularProgressIndicator(),
        ),
      );
    }
    final surah = text.surah(widget.surah);
    // A link can ask for verses that are not there.
    final from = widget.from.clamp(1, surah.length);
    final to = widget.to.clamp(from, surah.length);
    final card = cards
        .where(
          (c) =>
              c.surah == surah.number && c.fromAyah == from && c.toAyah == to,
        )
        .firstOrNull;
    final count = to - from + 1;
    final part = count == 1
        ? 1
        // Chosen once: a rating that starts the passage over must not move
        // the screen that is closing.
        : min(_part ??= (card?.step ?? 0) > 0 ? count : 0, count);
    final joined = part == count;
    final shownFrom = joined ? from : from + part;
    final shownTo = joined ? to : from + part;
    final theme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tabMemorize),
        actionsPadding: const EdgeInsetsDirectional.only(end: AppSpacing.unit),
        actions: [
          if (card != null)
            IconButton(
              tooltip: l10n.removeMemorize,
              icon: const Icon(AppIcons.removeCircle),
              onPressed: () => unawaited(_remove(from, to)),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
          children: [
            Semantics(
              header: true,
              child: Text(
                '${l10n.quranSurahName(surahTitle(settings, surah.name, surah.latinName))}'
                ' · ${l10n.versesOf(settings, from, to)}',
                textAlign: TextAlign.center,
                style: theme.titleMedium?.copyWith(color: context.colors.gold),
              ),
            ),
            if (count > 1)
              Row(
                children: [
                  IconButton(
                    tooltip: l10n.hifzPreviousPart,
                    icon: const Icon(AppIcons.previous),
                    onPressed: part > 0 ? () => _show(part: part - 1) : null,
                  ),
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        joined
                            ? l10n.hifzJoined
                            : l10n.quranVerse(settings.number(shownFrom)),
                        textAlign: TextAlign.center,
                        style: theme.titleSmall,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.hifzNextPart,
                    icon: const Icon(AppIcons.next),
                    onPressed: joined ? null : () => _show(part: part + 1),
                  ),
                ],
              ),
            const SizedBox(height: AppSpacing.unit),
            if (ref.watch(recitationsEnabledProvider)) ...[
              Center(
                child: OutlinedButton.icon(
                  icon: const Icon(AppIcons.listen, size: AppIconSize.inline),
                  label: Text(l10n.hifzListen, textAlign: TextAlign.center),
                  onPressed: () =>
                      unawaited(_listen(surah, shownFrom, shownTo)),
                ),
              ),
              const SizedBox(height: AppSpacing.unit * 2),
            ],
            HidingLevelChips(
              _level,
              onSelected: (level) => _show(level: level),
            ),
            const SizedBox(height: 16),
            _Verses(
              surah,
              from: shownFrom,
              to: shownTo,
              level: _level,
              revealed: _revealed,
              onReveal: (word) => setState(() => _revealed.add(word)),
            ),
            const SizedBox(height: AppSpacing.unit * 3),
            OutlinedButton.icon(
              icon: const Icon(AppIcons.target, size: AppIconSize.inline),
              label: Text(l10n.qhTestMe, textAlign: TextAlign.center),
              onPressed: () => context.push(
                AppRoutes.memorizeTest(surah.number, shownFrom, shownTo),
              ),
            ),
            if (joined)
              RecallRating(
                step: card?.step,
                onRate: ({required easy}) =>
                    unawaited(_rate(from, to, card?.step ?? 0, easy: easy)),
              )
            else ...[
              const SizedBox(height: AppSpacing.unit),
              FilledButton(
                onPressed: () => _show(part: part + 1),
                child: Text(
                  part == count - 1 ? l10n.hifzJoin : l10n.hifzNextVerse,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The verses, each followed by the sign of its end. With nothing hidden they
/// are one paragraph of the source text as it is.
class _Verses extends ConsumerWidget {
  const _Verses(
    this.surah, {
    required this.from,
    required this.to,
    required this.level,
    required this.revealed,
    required this.onReveal,
  });

  final Surah surah;
  final int from;
  final int to;
  final HidingLevel level;
  final Set<(int, int)> revealed;
  final ValueChanged<(int, int)> onReveal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final size = ref.watch(settingsProvider).quranReadingFontSize;
    final scaler = dhikrScaler(context, size);
    final colors = context.colors;
    final style = TextStyle(
      fontFamily: AppFonts.quran,
      fontSize: size,
      height: _lineHeight,
      color: colors.text,
    );
    String sign(int ayah) => '\u06DD${formatNumber(ayah, eastern: true)}';
    final gold = style.copyWith(color: colors.gold);

    if (level == HidingLevel.none) {
      return Text.rich(
        TextSpan(
          children: [
            for (var ayah = from; ayah <= to; ayah++) ...[
              TextSpan(text: surah.verses[ayah - 1]),
              TextSpan(
                text: '\u00A0${sign(ayah)}',
                semanticsLabel: ' ${l10n.quranVerse('$ayah')} ',
                style: gold,
              ),
              if (ayah < to) const TextSpan(text: ' '),
            ],
          ],
        ),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
        textScaler: scaler,
        style: style,
      );
    }

    return Wrap(
      textDirection: TextDirection.rtl,
      alignment: WrapAlignment.center,
      spacing: size * 0.25,
      children: [
        for (var ayah = from; ayah <= to; ayah++) ...[
          for (final (i, word) in versePieces(surah.verses[ayah - 1]).indexed)
            MemorizeWord(
              word,
              style: style,
              scaler: scaler,
              // Each verse hides by its own words, so that each keeps its
              // first one as a cue.
              hidden:
                  isWordHidden(
                    level,
                    i,
                    versePieces(surah.verses[ayah - 1]).length,
                  ) &&
                  !revealed.contains((ayah, i)),
              onReveal: () => onReveal((ayah, i)),
            ),
          Text(
            sign(ayah),
            semanticsLabel: l10n.quranVerse('$ayah'),
            style: gold,
            textScaler: scaler,
          ),
        ],
      ],
    );
  }
}
