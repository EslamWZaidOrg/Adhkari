import 'package:adhkari/app/icons.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/features/dhikr/quiet_action.dart';
import 'package:adhkari/features/my_wird/my_wird_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A snack bar that offers to take the last step back.
void showUndoSnackBar(
  ScaffoldMessengerState messenger, {
  required String message,
  required String undoLabel,
  required VoidCallback onUndo,
}) {
  messenger
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        // It goes by itself, although it has a button.
        persist: false,
        action: SnackBarAction(label: undoLabel, onPressed: onUndo),
      ),
    );
}

/// Adds a dhikr to the wird of the user, or takes it out. Tapping again right
/// after taking it out puts it back in its place with its number of times.
class MyWirdAction extends ConsumerStatefulWidget {
  const MyWirdAction(this.dhikr, {this.confirm = true, super.key});

  final Dhikr dhikr;

  /// Says so in a snack bar with an undo. Not in a sheet, which would hide it:
  /// there the label changing is the answer.
  final bool confirm;

  @override
  ConsumerState<MyWirdAction> createState() => _MyWirdActionState();
}

class _MyWirdActionState extends ConsumerState<MyWirdAction> {
  MyWirdItem? _removed;

  Future<void> _toggle(MyWirdItem? item) async {
    final db = ref.read(databaseProvider);
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final id = widget.dhikr.id;
    final removed = _removed;
    final Future<void> Function() undo;
    if (item != null) {
      _removed = item;
      await db.removeFromMyWird(id);
      undo = () => db.restoreMyWirdItem(item);
    } else {
      _removed = null;
      if (removed != null && removed.dhikrId == id) {
        await db.restoreMyWirdItem(removed);
      } else {
        await db.addToMyWird([(id, widget.dhikr.repeat)]);
      }
      undo = () => db.removeFromMyWird(id);
    }
    if (!widget.confirm) return;
    showUndoSnackBar(
      messenger,
      message: item != null ? l10n.removedFromMyWird : l10n.addedToMyWird,
      undoLabel: l10n.undo,
      onUndo: undo,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final items = ref.watch(myWirdItemsProvider).value;
    final item = items?.where((i) => i.dhikrId == widget.dhikr.id).firstOrNull;
    return QuietAction(
      icon: item == null ? AppIcons.addToWird : AppIcons.inWird,
      label: item == null ? l10n.addToMyWird : l10n.inMyWird,
      onPressed: items == null ? null : () => _toggle(item),
    );
  }
}
