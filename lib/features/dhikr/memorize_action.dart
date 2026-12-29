import 'package:adhkari/app/icons.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/features/dhikr/quiet_action.dart';
import 'package:adhkari/features/memorize/memorize_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Adds a dhikr to the memorization list, or takes it out.
class MemorizeAction extends ConsumerWidget {
  const MemorizeAction(this.dhikr, {this.confirm = true, super.key});

  final Dhikr dhikr;

  /// Says so in a snack bar. Not in a sheet, which would hide it: there the
  /// label changing is the answer.
  final bool confirm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final memorizing =
        ref.watch(memoCardsProvider).value?.any((c) => c.dhikrId == dhikr.id) ??
        false;
    return QuietAction(
      onPressed: () async {
        final db = ref.read(databaseProvider);
        if (memorizing) return db.removeMemoCard(dhikr.id);
        final messenger = ScaffoldMessenger.of(context);
        await db.saveMemoCard(dhikr.id, 0, ref.read(todayProvider));
        if (!confirm) return;
        messenger.showSnackBar(SnackBar(content: Text(l10n.addedToMemorize)));
      },
      icon: memorizing ? AppIcons.removeCircle : AppIcons.memorize,
      label: memorizing ? l10n.removeMemorize : l10n.addMemorize,
    );
  }
}
