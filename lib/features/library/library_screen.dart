import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final searching = _query.text.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabLibrary)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.screenMargin,
              vertical: AppSpacing.unit,
            ),
            child: TextField(
              controller: _query,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: l10n.searchHint,
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                suffixIcon: searching
                    ? IconButton(
                        onPressed: () => setState(_query.clear),
                        tooltip: l10n.clearSearch,
                        icon: const Icon(Icons.close),
                      )
                    : null,
              ),
            ),
          ),
          Expanded(
            child: searching ? _Results(_query.text) : const _Sections(),
          ),
        ],
      ),
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results(this.query);

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final found = ref.watch(contentProvider).search(query);
    if (found.isEmpty) {
      return EmptyNote(AppLocalizations.of(context).noResults);
    }
    return DhikrList(found);
  }
}

class _Sections extends ConsumerWidget {
  const _Sections();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final content = ref.watch(contentProvider);
    final number = ref.watch(settingsProvider).number;
    final showMissing = ref.watch(showsUnreviewedProvider);
    final favorites = ref.watch(favoritesProvider).value ?? const {};
    final saved = [
      for (final d in content.adhkar)
        if (favorites.contains(d.id)) d,
    ];
    return ListView(
      children: [
        for (final kind in WirdKind.values)
          if (content.has(kind) || showMissing)
            ListTile(
              enabled: content.has(kind),
              title: Text(l10n.wirdName(kind)),
              subtitle: Text(
                content.has(kind)
                    ? l10n.wirdSize(number(content.of(kind).length))
                    : l10n.comingSoon,
              ),
              trailing: content.has(kind)
                  ? const Icon(Icons.chevron_right)
                  : null,
              onTap: () => context.push(AppRoutes.wird(kind)),
            ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.screenMargin,
            AppSpacing.unit * 3,
            AppSpacing.screenMargin,
            AppSpacing.unit,
          ),
          child: Semantics(
            header: true,
            child: Text(
              l10n.favorites,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
        if (saved.isEmpty) EmptyNote(l10n.favoritesEmpty),
        for (final d in saved) DhikrTile(d),
      ],
    );
  }
}

/// All adhkar of one section.
class WirdListScreen extends ConsumerWidget {
  const WirdListScreen(this.kind, {super.key});

  final WirdKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context).wirdName(kind))),
      body: DhikrList(ref.watch(contentProvider).of(kind)),
    );
  }
}

class DhikrList extends StatelessWidget {
  const DhikrList(this.adhkar, {super.key});

  final List<Dhikr> adhkar;

  @override
  Widget build(BuildContext context) => ListView.separated(
    itemCount: adhkar.length,
    separatorBuilder: (_, _) => const Divider(height: 1),
    itemBuilder: (_, i) => DhikrTile(adhkar[i]),
  );
}

class DhikrTile extends ConsumerWidget {
  const DhikrTile(this.dhikr, {this.subtitle, this.onTap, super.key});

  final Dhikr dhikr;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final number = ref.watch(settingsProvider).number;
    return ListTile(
      title: Text(
        dhikr.text.replaceAll('\n', ' '),
        textDirection: TextDirection.rtl,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: dhikr.isQuran ? AppFonts.quran : AppFonts.dhikr,
          fontSize: 20,
          height: 1.9,
        ),
      ),
      subtitle: Text(
        subtitle ??
            AppLocalizations.of(context).repeatTimes(number(dhikr.repeat)),
      ),
      onTap: onTap ?? () => context.push(AppRoutes.dhikr(dhikr.id)),
    );
  }
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
