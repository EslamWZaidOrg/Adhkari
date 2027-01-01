import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/wird_planner.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/home/time_sheet.dart';
import 'package:adhkari/features/home/today_card.dart';
import 'package:adhkari/features/progress/progress_screen.dart';
import 'package:adhkari/features/session/session_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The wird of this hour: its time of day and progress in a ring, its name, a
/// line that speaks to the user and one button.
class HeroCard extends ConsumerWidget {
  const HeroCard(this.kind, {super.key});

  /// Null when there is no content at all.
  final WirdKind? kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final kind = this.kind;
    return AppCard(
      variant: AppCardVariant.hero,
      pattern: false,
      padding: EdgeInsetsDirectional.zero,
      gradient: switch (kind) {
        WirdKind.morning || WirdKind.waking => colors.morningGradient,
        WirdKind.evening || WirdKind.afterPrayer => colors.eveningGradient,
        WirdKind.sleep || null => colors.nightGradient,
      },
      child: Padding(
        padding: const EdgeInsetsDirectional.all(AppSpacing.card),
        child: kind == null
            ? Text(
                AppLocalizations.of(context).noContent,
                textAlign: TextAlign.center,
              )
            : _CurrentWird(kind),
      ),
    );
  }
}

class _CurrentWird extends ConsumerWidget {
  const _CurrentWird(this.kind);

  final WirdKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final settings = ref.watch(settingsProvider);
    final number = settings.number;
    final progress = ref.watch(wirdProgressProvider(kind));
    final adhkar = progress?.adhkar ?? ref.watch(contentProvider).of(kind);
    final counts = ref.watch(wirdCountsProvider(kind));
    final total = progress?.total ?? adhkar.length;
    final completed = isWirdFinished(progress);
    final done = completed ? total : progress?.done ?? 0;
    final started = (progress?.started ?? false) && !completed;
    final returning = ref.watch(isReturningProvider);

    // An estimate from the reading speed of this phone, of what is left.
    final left = [
      for (final d in adhkar)
        if ((counts[d.id] ?? 0) < d.repeat) d,
    ];
    final seconds = totalReadingTime(
      started ? left : adhkar,
      settings.secondsPerWord,
    ).inSeconds;
    final minutes = (seconds / 60).ceil().clamp(1, 999);

    final line = completed
        ? l10n.homeLineDone
        : returning
        ? l10n.welcomeBack
        : started
        ? l10n.homeLineMiddle
        : switch (kind) {
            WirdKind.morning => l10n.homeLineMorning,
            WirdKind.evening => l10n.homeLineEvening,
            WirdKind.sleep => l10n.homeLineSleep,
            _ => l10n.homeLineOther,
          };

    final stacked =
        hasLargeText(context) && MediaQuery.sizeOf(context).width < 400;
    // Large text and the senior mode keep the roomy card.
    final roomy = settings.seniorMode || hasLargeText(context);
    // With large text on a short screen the button comes first, not the ring:
    // the line under the name says the progress too.
    final showRing = !stacked || MediaQuery.sizeOf(context).height >= 700;
    final ring = ExcludeSemantics(
      child: ProgressRing(
        value: total == 0 ? 0 : done / total,
        size: roomy ? 80 : 56,
        stroke: roomy ? 5 : 4,
        child: completed
            ? DoneMark(size: roomy ? 40 : 28)
            : Icon(
                AppIcons.wird(kind),
                size: roomy ? AppIconSize.feature : AppIconSize.normal,
                color: colors.gold,
              ),
      ),
    );
    final align = stacked ? TextAlign.center : TextAlign.start;
    final words = Column(
      crossAxisAlignment: stacked
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            completed
                ? l10n.wirdDone(l10n.wirdName(kind))
                : l10n.wirdName(kind),
            textAlign: align,
            style: roomy ? theme.headlineSmall : theme.titleLarge,
          ),
        ),
        Wrap(
          alignment: stacked ? WrapAlignment.center : WrapAlignment.start,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.unit,
          children: [
            Text(
              started
                  ? l10n.wirdProgress(number(done), number(total))
                  : l10n.wirdSize(number(total)),
              textAlign: align,
              style: theme.titleSmall?.copyWith(color: colors.gold),
            ),
            if (!completed)
              Text(
                started
                    ? l10n.homeTimeLeft(minutes, number(minutes))
                    : l10n.homeTimeNeeded(minutes, number(minutes)),
                textAlign: align,
                style: theme.bodySmall,
              ),
          ],
        ),
        if (!roomy) Text(line, style: theme.bodySmall),
      ],
    );

    final button = completed
        ? OutlinedButton(
            // It stays finished until the first count.
            onPressed: () async {
              await ref
                  .read(databaseProvider)
                  .restart(ref.read(todayProvider), kind);
              if (context.mounted) _open(context);
            },
            child: Text(l10n.readAgain),
          )
        : FilledButton(
            onPressed: () => _open(context),
            child: Text(started ? l10n.resume : l10n.start),
          );
    final timed = !completed && canLimitTime(adhkar)
        ? TextButton.icon(
            onPressed: () => showTimeSheet(context, kind),
            icon: const Icon(AppIcons.clock, size: AppIconSize.inline),
            label: Text(l10n.timeQuestion),
          )
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stacked)
          Column(
            children: [
              if (showRing) ...[ring, const SizedBox(height: 12)],
              words,
            ],
          )
        else
          Row(
            children: [
              ring,
              const SizedBox(width: 16),
              Expanded(child: words),
            ],
          ),
        if (roomy) ...[
          const SizedBox(height: 16),
          Text(line, textAlign: align, style: theme.bodyLarge),
          const SizedBox(height: 16),
          button,
          if (timed != null) ...[const SizedBox(height: 4), timed],
        ] else ...[
          const SizedBox(height: AppSpacing.unit),
          // One line: the start, and beside it the way to shorten it.
          if (timed == null || MediaQuery.sizeOf(context).width < 340) ...[
            button,
            ?timed,
          ] else
            Row(
              children: [
                Expanded(child: button),
                const SizedBox(width: 4),
                timed,
              ],
            ),
        ],
      ],
    );
  }

  void _open(BuildContext context) => context.push(AppRoutes.session(kind));
}
