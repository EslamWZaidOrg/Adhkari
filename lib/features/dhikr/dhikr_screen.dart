import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/counter_button.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/dhikr/documentation_sheet.dart';
import 'package:adhkari/features/memorize/memorize_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final favoritesProvider = StreamProvider<Set<String>>(
  (ref) => ref.watch(databaseProvider).watchFavorites(),
);

/// One dhikr outside a session: read, save, memorize.
class DhikrScreen extends ConsumerWidget {
  const DhikrScreen(this.dhikr, {super.key});

  final Dhikr dhikr;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final db = ref.watch(databaseProvider);
    final isFavorite =
        ref.watch(favoritesProvider).value?.contains(dhikr.id) ?? false;
    final memorizing =
        ref.watch(memoCardsProvider).value?.any((c) => c.dhikrId == dhikr.id) ??
        false;
    final occasion = l10n.occasionOf(dhikr);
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
            icon: Icon(isFavorite ? Icons.star : Icons.star_border),
          ),
          IconButton(
            onPressed: () => showDocumentation(context, dhikr),
            tooltip: l10n.documentation,
            icon: const Icon(Icons.info_outline),
          ),
        ],
      ),
      bottomNavigationBar: dhikr.repeat > 1 ? _Repeats(dhikr) : null,
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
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
          if (occasion != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                bottom: AppSpacing.unit * 2,
              ),
              child: Text(
                occasion,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: Theme.of(context).colorScheme.primary),
              ),
            ),
          DhikrText(dhikr, fontSize: settings.readingFontSize),
          DhikrTranslation(dhikr),
          const SizedBox(height: AppSpacing.unit * 2),
          Text(
            l10n.repeatTimes(settings.number(dhikr.repeat)),
            textAlign: TextAlign.center,
          ),
          if (!settings.seniorMode) ...[
            const SizedBox(height: AppSpacing.unit * 4),
            OutlinedButton.icon(
              onPressed: () async {
                if (memorizing) return db.removeMemoCard(dhikr.id);
                final messenger = ScaffoldMessenger.of(context);
                await db.saveMemoCard(dhikr.id, 0, ref.read(todayProvider));
                messenger.showSnackBar(
                  SnackBar(content: Text(l10n.addedToMemorize)),
                );
              },
              icon: Icon(memorizing ? Icons.remove : Icons.psychology_outlined),
              label: Text(memorizing ? l10n.removeMemorize : l10n.addMemorize),
            ),
          ],
        ],
      ),
    );
  }
}

/// Counts the repeats of a dhikr that is read on its own. Nothing is stored.
class _Repeats extends ConsumerStatefulWidget {
  const _Repeats(this.dhikr);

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
    return SafeArea(
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          vertical: AppSpacing.unit * 2,
        ),
        child: CounterButton(
          done: number(_count),
          total: number(widget.dhikr.repeat),
          doneLabel: _complete ? AppLocalizations.of(context).readAgain : null,
          onTap: _tap,
        ),
      ),
    );
  }
}
