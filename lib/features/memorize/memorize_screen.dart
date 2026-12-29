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
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/memorize/review_steps.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

final memoCardsProvider = StreamProvider<List<MemoCard>>(
  (ref) => ref.watch(databaseProvider).watchMemoCards(),
);

/// How many reviews are waiting today. Senior mode does not press.
final dueCountProvider = Provider<int>((ref) {
  if (ref.watch(settingsProvider.select((s) => s.seniorMode))) return 0;
  final content = ref.watch(contentProvider);
  final today = ref.watch(todayProvider);
  return (ref.watch(memoCardsProvider).value ?? const <MemoCard>[])
      .where(
        (c) =>
            content.byId(c.dhikrId) != null && c.dueDay.compareTo(today) <= 0,
      )
      .length;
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
    final due = cards.where((c) => c.$1.dueDay.compareTo(today) <= 0);
    final later = cards.where((c) => c.$1.dueDay.compareTo(today) > 0);

    Widget tile((MemoCard, Dhikr) entry, {bool showDate = false}) => Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 12),
      child: DhikrTile(
        entry.$2,
        compact: true,
        subtitle: showDate
            ? l10n.dueOn(l10n.date(parseDayKey(entry.$1.dueDay), settings))
            : null,
        trailing: ReviewSteps(entry.$1.step),
        onTap: () => context.push(AppRoutes.memorizeDhikr(entry.$2.id)),
      ),
    );
    void openLibrary() => context.go(AppRoutes.library);
    final bottomRoom = MediaQuery.paddingOf(context).bottom;

    return cards.isEmpty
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
                  count: due.length,
                  number: settings.number(due.length),
                ),
              ),
              const SizedBox(height: 16),
              for (final entry in due) tile(entry),
              if (later.isNotEmpty) ...[
                const SizedBox(height: 20),
                SectionHeader(l10n.learning),
                const SizedBox(height: AppSpacing.unit),
                for (final entry in later) tile(entry, showDate: true),
              ],
              const SizedBox(height: AppSpacing.unit),
              OutlinedButton(
                onPressed: openLibrary,
                child: Text(l10n.chooseDhikr),
              ),
            ],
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
              FilledButton(onPressed: onChoose, child: Text(l10n.chooseDhikr)),
            ],
          ),
        ),
      ),
    );
  }
}
