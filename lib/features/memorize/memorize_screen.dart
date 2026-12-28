import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

final memoCardsProvider = StreamProvider<List<MemoCard>>(
  (ref) => ref.watch(databaseProvider).watchMemoCards(),
);

class MemorizeScreen extends ConsumerWidget {
  const MemorizeScreen({super.key});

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

    Widget header(String text) => Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.screenMargin,
        vertical: AppSpacing.unit,
      ),
      child: Semantics(
        header: true,
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      ),
    );
    Widget tile((MemoCard, Dhikr) entry, {bool showDate = false}) => DhikrTile(
      entry.$2,
      subtitle: showDate
          ? l10n.dueOn(l10n.date(parseDayKey(entry.$1.dueDay), settings))
          : null,
      onTap: () => context.push(AppRoutes.memorizeDhikr(entry.$2.id)),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabMemorize)),
      body: ListView(
        children: [
          if (cards.isEmpty)
            EmptyNote(l10n.memorizeEmpty)
          else ...[
            header(l10n.dueToday),
            if (due.isEmpty) EmptyNote(l10n.nothingDue),
            for (final entry in due) tile(entry),
            if (later.isNotEmpty) header(l10n.learning),
            for (final entry in later) tile(entry, showDate: true),
          ],
          Padding(
            padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
            child: OutlinedButton(
              onPressed: () => context.go(AppRoutes.library),
              child: Text(l10n.chooseDhikr),
            ),
          ),
        ],
      ),
    );
  }
}
