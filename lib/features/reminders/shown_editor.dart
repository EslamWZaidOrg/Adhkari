import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/host.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/push/news_status_row.dart';
import 'package:adhkari/features/push/push_providers.dart';
import 'package:adhkari/features/reminders/popup_plan.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final popupAllowedProvider = FutureProvider<bool>(
  (ref) => const PopupChannel().isAllowed(),
);

/// What stays or appears on the screen: the news of the library, the pinned
/// dhikr, the card of the lock screen and the short dhikr over other apps.
class ShownEditor extends ConsumerStatefulWidget {
  const ShownEditor({this.popupOnly = false, super.key});

  /// Only the dhikr over other apps, which stands with the other dhikr of the
  /// day; else everything but it.
  final bool popupOnly;

  @override
  ConsumerState<ShownEditor> createState() => _ShownEditorState();
}

class _ShownEditorState extends ConsumerState<ShownEditor> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Back from the page of the permission.
    _lifecycle = AppLifecycleListener(
      onResume: () => ref
        ..invalidate(popupAllowedProvider)
        ..invalidate(newsStateProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final allowed = ref.watch(popupAllowedProvider).value ?? true;

    Widget row(
      String title,
      String note,
      bool value,
      AppSettings Function(AppSettings, bool) edit, {
      Future<void> Function()? then,
    }) => SwitchListTile(
      contentPadding: const EdgeInsetsDirectional.symmetric(
        horizontal: 16,
        vertical: 6,
      ),
      title: Text(title),
      subtitle: Text(note),
      value: value,
      onChanged: (on) async {
        final controller = ref.read(settingsProvider.notifier);
        final why = l10n.permissionWhyNudges;
        if (on && !await ensureNotificationsAllowed(context, ref, why: why)) {
          return;
        }
        await controller.change((s) => edit(s, on));
        if (on) await then?.call();
      },
    );

    return ListGroup(
      children: [
        if (!widget.popupOnly && ref.watch(pushGatewayProvider) != null) ...[
          row(
            l10n.remotePushTitle,
            l10n.remotePushNote,
            settings.instantNews,
            (s, on) => s.copyWith(instantNews: on),
          ),
          const NewsStatusRow(),
        ],
        // On an iPhone it is the push of the library that this turns off.
        if (!widget.popupOnly &&
            (!isIOS || ref.watch(pushGatewayProvider) != null))
          row(
            l10n.libraryNewsSwitch,
            l10n.libraryNewsNote,
            settings.libraryNews,
            (s, on) => s.copyWith(libraryNews: on),
          ),
        // An iPhone does nothing in the background: its news come by push.
        if (!isIOS && !widget.popupOnly) ...[
          row(
            l10n.pinnedSwitch,
            l10n.pinnedNote,
            settings.pinned,
            (s, on) => s.copyWith(pinned: on),
          ),
          row(
            l10n.lockCardSwitch,
            l10n.lockCardNote,
            settings.lockCard,
            (s, on) => s.copyWith(lockCard: on),
          ),
        ],
        if (!isIOS && widget.popupOnly)
          row(
            l10n.popupSwitch,
            settings.popup && !allowed ? l10n.popupNeeds : l10n.popupNote,
            settings.popup,
            (s, on) => s.copyWith(popup: on),
            then: () async {
              const channel = PopupChannel();
              if (!await channel.isAllowed()) await channel.openSettings();
            },
          ),
      ],
    );
  }
}
