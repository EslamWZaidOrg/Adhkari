import 'package:adhkari/app/back_fallback.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/favorite_button.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/library/library_screen.dart';
import 'package:adhkari/features/memorize/memorize_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// What the user keeps: the favorites, and what is being memorized.
class SavedScreen extends ConsumerStatefulWidget {
  const SavedScreen({this.memorize = false, super.key});

  /// Opens on the memorization.
  final bool memorize;

  @override
  ConsumerState<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends ConsumerState<SavedScreen> {
  late bool _memorize = widget.memorize;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final senior = ref.watch(settingsProvider.select((s) => s.seniorMode));
    final cards = ref.watch(memoCardsProvider).value ?? const [];
    final verses = ref.watch(quranMemoCardsProvider).value ?? const [];
    // Senior mode keeps it simple, until there is something to memorize.
    final segments =
        !senior || widget.memorize || cards.isNotEmpty || verses.isNotEmpty;
    final due = ref.watch(dueCountProvider);
    final number = ref.watch(settingsProvider).number;
    return BackFallback(
      location: AppRoutes.library,
      title: l10n.savedTitle,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (segments)
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.screenMargin,
                vertical: AppSpacing.unit,
              ),
              child: _Segments(
                memorize: _memorize,
                labels: (
                  l10n.favorites,
                  due == 0
                      ? l10n.savedMemorize
                      : '${l10n.savedMemorize} (${number(due)})',
                ),
                onChanged: (value) => setState(() => _memorize = value),
              ),
            ),
          Expanded(
            child: segments && _memorize
                ? const MemorizeView()
                : const _Favorites(),
          ),
        ],
      ),
    );
  }
}

/// Two halves of one switch. They stand under one another with large text.
class _Segments extends StatelessWidget {
  const _Segments({
    required this.memorize,
    required this.labels,
    required this.onChanged,
  });

  final bool memorize;
  final (String, String) labels;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    final stacked = hasLargeText(context);
    Widget segment(bool value, String label) {
      final selected = value == memorize;
      return Semantics(
        container: true,
        button: true,
        selected: selected,
        child: Material(
          color: selected
              ? colors.goldBright.withValues(alpha: 0.16)
              : const Color(0x00000000),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.small),
            side: selected
                ? BorderSide(color: colors.gold)
                : const BorderSide(color: Color(0x00000000)),
          ),
          child: InkWell(
            onTap: () => onChanged(value),
            borderRadius: BorderRadius.circular(AppRadius.small),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Center(
                heightFactor: 1,
                child: Padding(
                  padding: const EdgeInsetsDirectional.all(8),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: theme.titleSmall?.copyWith(
                      color: selected ? colors.gold : colors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final halves = [segment(false, labels.$1), segment(true, labels.$2)];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(AppRadius.medium),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(4),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: halves,
              )
            : Row(children: [for (final h in halves) Expanded(child: h)]),
      ),
    );
  }
}

class _Favorites extends ConsumerWidget {
  const _Favorites();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ids = ref.watch(favoritesProvider).value ?? const <String>{};
    final adhkar = [
      for (final d in ref.watch(contentProvider).adhkar)
        if (ids.contains(d.id)) d,
    ];
    if (adhkar.isNotEmpty) return DhikrList(adhkar);
    return Center(
      child: SingleChildScrollView(
        padding:
            const EdgeInsetsDirectional.all(AppSpacing.screenMargin) +
            EdgeInsetsDirectional.only(
              bottom: MediaQuery.paddingOf(context).bottom,
            ),
        child: AppEntrance(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EmptyNote(l10n.favoritesEmpty, icon: AppIcons.saved),
              FilledButton(
                onPressed: () => context.go(AppRoutes.library),
                child: Text(l10n.chooseDhikr),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
