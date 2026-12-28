import 'package:adhkari/app/labels.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

Future<int?> pickMinute(BuildContext context, int minute) async {
  final picked = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
  );
  return picked == null ? null : picked.hour * 60 + picked.minute;
}

/// Switches and times of the three reminders. Asks for the notification
/// permission only after a reminder is chosen.
class ReminderEditor extends ConsumerWidget {
  const ReminderEditor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final content = ref.watch(contentProvider);
    return Column(
      children: [
        for (final kind in WirdKind.timed)
          if (content.has(kind)) ...[
            SwitchListTile(
              title: Text(l10n.wirdName(kind)),
              value: settings.reminders[kind]!.enabled,
              onChanged: (on) => _toggle(context, ref, kind, on),
            ),
            if (settings.reminders[kind]!.enabled)
              ListTile(
                title: Text(l10n.reminderTime),
                trailing: Text(
                  l10n.clockTime(settings.reminders[kind]!.minute, settings),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                onTap: () async {
                  final minute = await pickMinute(
                    context,
                    settings.reminders[kind]!.minute,
                  );
                  if (minute != null) {
                    await _save(ref, kind, enabled: true, minute: minute);
                  }
                },
              ),
          ],
      ],
    );
  }

  Future<void> _save(
    WidgetRef ref,
    WirdKind kind, {
    required bool enabled,
    int? minute,
  }) => ref
      .read(settingsProvider.notifier)
      .change(
        (s) => s.copyWith(
          reminders: {
            ...s.reminders,
            kind: ReminderSetting(
              enabled: enabled,
              minute: minute ?? s.reminders[kind]!.minute,
            ),
          },
        ),
      );

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    WirdKind kind,
    bool on,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final service = ref.read(reminderServiceProvider);
    if (on && !await service.isAllowed()) {
      if (!context.mounted) return;
      final agreed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text(l10n.permissionTitle),
          content: Text(l10n.permissionWhy),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.notNow),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.allow),
            ),
          ],
        ),
      );
      if (agreed != true) return;
      if (!await service.requestPermission()) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(l10n.permissionDenied),
            action: SnackBarAction(
              label: l10n.openSettings,
              onPressed: service.openSettings,
            ),
          ),
        );
        return;
      }
    }
    await _save(ref, kind, enabled: on);
  }
}
