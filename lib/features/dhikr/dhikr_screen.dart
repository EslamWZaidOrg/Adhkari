import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/counter_button.dart';
import 'package:adhkari/features/dhikr/dhikr_actions.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/dhikr/documentation_sheet.dart';
import 'package:adhkari/features/dhikr/occasion_heading.dart';
import 'package:adhkari/features/dhikr/quiet_action.dart';
import 'package:adhkari/features/dhikr/reading_scroll.dart';
import 'package:adhkari/features/memorize/memorize_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

final favoritesProvider = StreamProvider<Set<String>>(
  (ref) => ref.watch(databaseProvider).watchFavorites(),
);

/// One dhikr outside a session: read, save, memorize, share. Opened from a
/// [chapter], it leads to the dhikr before and after it there.
class DhikrScreen extends ConsumerWidget {
  const DhikrScreen(this.dhikr, {this.chapter, super.key});

  final Dhikr dhikr;
  final Chapter? chapter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final db = ref.watch(databaseProvider);
    final isFavorite =
        ref.watch(favoritesProvider).value?.contains(dhikr.id) ?? false;
    final memorizing =
        ref.watch(memoCardsProvider).value?.any((c) => c.dhikrId == dhikr.id) ??
        false;
    final occasion = l10n.occasionOf(dhikr);
    final chapter = this.chapter;
    final siblings = chapter == null
        ? const <Dhikr>[]
        : ref.watch(contentProvider).inChapter(chapter);
    final index = siblings.indexWhere((d) => d.id == dhikr.id);
    return Scaffold(
      appBar: AppBar(
        actionsPadding: const EdgeInsetsDirectional.only(end: AppSpacing.unit),
        actions: [
          IconButton(
            onPressed: () => db.setFavorite(
              dhikr.id,
              ref.read(clockProvider)(),
              on: !isFavorite,
            ),
            tooltip: isFavorite ? l10n.removeFavorite : l10n.addFavorite,
            icon: Icon(
              isFavorite ? Icons.star : Icons.star_border,
              color: isFavorite ? colors.gold : null,
            ),
          ),
          IconButton(
            onPressed: () => showDocumentation(context, dhikr),
            tooltip: l10n.documentation,
            icon: const Icon(Icons.info_outline),
          ),
        ],
      ),
      bottomNavigationBar: dhikr.repeat > 1 || index >= 0
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  vertical: AppSpacing.unit,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (dhikr.repeat > 1)
                      _Repeats(dhikr, key: ValueKey(dhikr.id)),
                    if (index >= 0)
                      _Neighbours(
                        chapter: chapter!,
                        siblings: siblings,
                        index: index,
                      ),
                  ],
                ),
              ),
            )
          : null,
      body: ReadingScroll(
        key: ValueKey(dhikr.id),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!dhikr.reviewed)
              const Center(
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    bottom: AppSpacing.unit * 2,
                  ),
                  child: UnreviewedBadge(),
                ),
              ),
            if (occasion != null) OccasionHeading(occasion),
            DhikrText(dhikr, fontSize: settings.readingFontSize),
            DhikrTranslation(dhikr),
            const SizedBox(height: AppSpacing.unit * 3),
            Text(
              l10n.repeatTimes(settings.number(dhikr.repeat)),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.unit * 2),
            const Divider(),
            const SizedBox(height: AppSpacing.unit),
            // Senior mode keeps to reading; the documentation sheet still
            // offers copy and share.
            if (!settings.seniorMode)
              DhikrActions(
                dhikr,
                leading: [
                  QuietAction(
                    onPressed: () async {
                      if (memorizing) return db.removeMemoCard(dhikr.id);
                      final messenger = ScaffoldMessenger.of(context);
                      await db.saveMemoCard(
                        dhikr.id,
                        0,
                        ref.read(todayProvider),
                      );
                      messenger.showSnackBar(
                        SnackBar(content: Text(l10n.addedToMemorize)),
                      );
                    },
                    icon: memorizing
                        ? Icons.remove_circle_outline
                        : Icons.psychology_outlined,
                    label: memorizing ? l10n.removeMemorize : l10n.addMemorize,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Moves through a chapter, replacing the screen so that back still leads to
/// where the chapter was opened from.
class _Neighbours extends ConsumerWidget {
  const _Neighbours({
    required this.chapter,
    required this.siblings,
    required this.index,
  });

  final Chapter chapter;
  final List<Dhikr> siblings;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final number = ref.watch(settingsProvider).number;
    VoidCallback? open(int at) {
      if (at < 0 || at >= siblings.length) return null;
      return () {
        final route = AppRoutes.dhikr(siblings[at].id, chapter: chapter);
        context.canPop() ? context.pushReplacement(route) : context.go(route);
      };
    }

    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.unit,
      ),
      child: Row(
        children: [
          Expanded(
            child: QuietAction(
              icon: Icons.navigate_before,
              label: l10n.previousDhikr,
              onPressed: open(index - 1),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.unit,
            ),
            child: Text(
              l10n.progressOf(number(index + 1), number(siblings.length)),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: QuietAction(
              icon: Icons.navigate_next,
              label: l10n.nextDhikr,
              onPressed: open(index + 1),
            ),
          ),
        ],
      ),
    );
  }
}

/// Counts the repeats of a dhikr that is read on its own. Nothing is stored.
class _Repeats extends ConsumerStatefulWidget {
  const _Repeats(this.dhikr, {super.key});

  final Dhikr dhikr;

  @override
  ConsumerState<_Repeats> createState() => _RepeatsState();
}

class _RepeatsState extends ConsumerState<_Repeats> {
  int _count = 0;

  bool get _complete => _count >= widget.dhikr.repeat;

  void _tap() {
    setState(() => _count = _complete ? 0 : _count + 1);
    if (!ref.read(settingsProvider).haptics) return;
    (_complete ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact())
        .ignore();
  }

  @override
  Widget build(BuildContext context) {
    final number = ref.watch(settingsProvider).number;
    return CounterButton(
      done: number(_count),
      total: number(widget.dhikr.repeat),
      progress: _count / widget.dhikr.repeat,
      doneLabel: _complete ? AppLocalizations.of(context).readAgain : null,
      onTap: _tap,
    );
  }
}
