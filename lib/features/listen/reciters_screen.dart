/// The reciters, each once: the starred ones first, then the well-known ones,
/// then the rest.
library;

import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/recitation.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/library/library_screen.dart' show EmptyNote;
import 'package:adhkari/features/listen/listen_data.dart';
import 'package:adhkari/features/listen/reciter_avatar.dart';
import 'package:adhkari/features/listen/reciter_choice.dart';
import 'package:adhkari/features/listen/recitation_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class RecitersScreen extends ConsumerStatefulWidget {
  const RecitersScreen({super.key});

  @override
  ConsumerState<RecitersScreen> createState() => _RecitersScreenState();
}

class _RecitersScreenState extends ConsumerState<RecitersScreen> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(settingsProvider).language.code;
    final catalog = ref.watch(recitationCatalogProvider).value;
    final prefs = ref.watch(recitationPrefsProvider).value;
    final query = _query.text.trim();

    final rows = <Object>[];
    if (catalog != null && prefs != null) {
      final (:starred, :known, :others) = catalog.ordered(
        query,
        language,
        prefs.favorites,
      );
      rows
        ..addAll(starred)
        ..addAll([if (known.isNotEmpty) l10n.listenKnown, ...known])
        ..addAll([if (others.isNotEmpty) l10n.listenAll, ...others]);
    }
    final chosen = catalog == null || prefs == null
        ? null
        : catalog.byId(prefs.reading) ?? catalog.fallback;
    // Above the list, but out of the way of a search.
    if (chosen != null && query.isEmpty) rows.insert(0, true);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.listenReciters)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.screenMargin,
              vertical: AppSpacing.unit,
            ),
            child: AppSearchField(
              controller: _query,
              hint: l10n.listenSearchReciter,
              clearTooltip: l10n.clearSearch,
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: catalog == null || prefs == null
                ? const Center(child: CircularProgressIndicator())
                : rows.isEmpty
                ? SingleChildScrollView(
                    child: EmptyNote(l10n.noResults, icon: AppIcons.noResults),
                  )
                : ListView.builder(
                    padding: EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.screenMargin,
                      0,
                      AppSpacing.screenMargin,
                      AppSpacing.unit * 2 +
                          MediaQuery.paddingOf(context).bottom,
                    ),
                    itemCount: rows.length,
                    itemBuilder: (context, i) => switch (rows[i]) {
                      true => ChosenReciterCard(
                        chosen!,
                        language: language,
                        pictureSize: 72,
                      ),
                      final Reading reading => _ReadingRow(
                        key: ValueKey(reading.id),
                        reading,
                        chosen: reading.id == chosen?.id,
                        favorite: prefs.favorites.contains(reading.id),
                      ),
                      final title => SectionHeader('$title'),
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ReadingRow extends ConsumerWidget {
  const _ReadingRow(
    this.reading, {
    required this.chosen,
    required this.favorite,
    super.key,
  });

  final Reading reading;
  final bool chosen;
  final bool favorite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(settingsProvider).language.code;
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    final name = reading.name(language);
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppMotion.slow,
      curve: AppMotion.curve,
      margin: const EdgeInsetsDirectional.only(bottom: 4),
      padding: const EdgeInsetsDirectional.only(start: 6),
      decoration: BoxDecoration(
        color: chosen
            ? chosenTint(colors)
            : chosenTint(colors).withValues(alpha: 0),
        border: Border.all(
          color: chosen ? colors.gold : colors.gold.withValues(alpha: 0),
          width: 1.5,
        ),
        borderRadius: BorderRadius.circular(AppRadius.medium),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Row(
          children: [
            ReciterAvatar(reciter: reading.reciter, name: name, chosen: chosen),
            Expanded(
              child: Semantics(
                container: true,
                selected: chosen,
                child: NavRow(
                  title: name,
                  subtitle: [
                    reading.style(language),
                    if (!reading.timed) l10n.listenUntimed,
                  ].join(' · '),
                  trailing: chosen
                      ? DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.gold,
                            borderRadius: BorderRadius.circular(
                              AppRadius.small,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsetsDirectional.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            child: Text(
                              l10n.qbChosen,
                              style: theme.labelMedium?.copyWith(
                                color: colors.onGold,
                              ),
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                  onTap: () {
                    unawaited(
                      ref.read(recitationProvider.notifier).choose(reading),
                    );
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(content: Text(l10n.qbNowVoice(name))),
                      );
                  },
                ),
              ),
            ),
            IconButton(
              tooltip: favorite
                  ? l10n.listenRemoveFavorite
                  : l10n.listenAddFavorite,
              isSelected: favorite,
              icon: Icon(
                favorite ? AppIcons.starFill : AppIcons.star,
                color: favorite ? context.colors.gold : null,
              ),
              onPressed: () => unawaited(
                changeRecitationPrefs(
                  ref.read(databaseProvider),
                  (p) => p.copyWith(
                    favorites: favorite
                        ? ({...p.favorites}..remove(reading.id))
                        : {...p.favorites, reading.id},
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
