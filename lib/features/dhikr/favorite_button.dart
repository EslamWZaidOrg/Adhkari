import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final favoritesProvider = StreamProvider<Set<String>>(
  (ref) => ref.watch(databaseProvider).watchFavorites(),
);

/// The bookmark of the top bar of a reading screen.
class FavoriteButton extends ConsumerWidget {
  const FavoriteButton(this.dhikr, {super.key});

  final Dhikr dhikr;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isFavorite =
        ref.watch(favoritesProvider).value?.contains(dhikr.id) ?? false;
    return IconButton(
      onPressed: () => ref
          .read(databaseProvider)
          .setFavorite(dhikr.id, ref.read(clockProvider)(), on: !isFavorite),
      tooltip: isFavorite ? l10n.removeFavorite : l10n.addFavorite,
      icon: Icon(
        isFavorite ? AppIcons.savedFill : AppIcons.saved,
        color: isFavorite ? context.colors.gold : null,
      ),
    );
  }
}
