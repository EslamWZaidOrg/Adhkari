/// The reciters: the well-known ones first, then all of them with a search.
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
      final found = catalog.search(query, language);
      if (query.isEmpty) {
        final favorites = [
          for (final r in found)
            if (prefs.favorites.contains(r.id)) r,
        ];
        if (favorites.isNotEmpty) {
          rows
            ..add(l10n.listenFavorites)
            ..addAll(favorites);
        }
        rows
          ..add(l10n.listenKnown)
          ..addAll(catalog.curated)
          ..add(l10n.listenAll);
      }
      rows.addAll(found);
    }
    final chosen = catalog == null || prefs == null
        ? null
        : (catalog.byId(prefs.reading) ?? catalog.fallback).id;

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
                      final Reading reading => _ReadingRow(
                        reading,
                        chosen: reading.id == chosen,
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
  });

  final Reading reading;
  final bool chosen;
  final bool favorite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final language = ref.watch(settingsProvider).language.code;
    return Row(
      children: [
        Expanded(
          child: Semantics(
            container: true,
            selected: chosen,
            child: NavRow(
              title: reading.name(language),
              subtitle: [
                reading.style(language),
                if (!reading.timed) l10n.listenUntimed,
              ].join(' · '),
              trailing: chosen
                  ? Icon(AppIcons.check, color: context.colors.gold)
                  : const SizedBox.shrink(),
              onTap: () {
                unawaited(
                  ref.read(recitationProvider.notifier).choose(reading),
                );
                unawaited(Navigator.maybePop(context));
              },
            ),
          ),
        ),
        IconButton(
          tooltip: favorite
              ? l10n.listenRemoveFavorite
              : l10n.listenAddFavorite,
          isSelected: favorite,
          icon: Icon(favorite ? AppIcons.starFill : AppIcons.star),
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
    );
  }
}
