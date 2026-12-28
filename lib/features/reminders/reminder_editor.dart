import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/clock.dart';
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

Future<void> _save(
  WidgetRef ref,
  WirdKind kind,
  ReminderSetting Function(ReminderSetting) edit,
) => ref
    .read(settingsProvider.notifier)
    .change(
      (s) => s.copyWith(
        reminders: {...s.reminders, kind: edit(s.reminders[kind]!)},
      ),
    );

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
            if (settings.reminders[kind]!.enabled) _ReminderTime(kind),
          ],
      ],
    );
  }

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
    await _save(ref, kind, (r) => r.copyWith(enabled: on));
  }
}

/// A fixed time, or some minutes after a prayer once a city is chosen.
class _ReminderTime extends ConsumerWidget {
  const _ReminderTime(this.kind);

  static const _offsets = [0, 5, 10, 15, 20, 30, 45, 60, 90, 120];

  final WirdKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final reminder = settings.reminders[kind]!;
    final prayer = settings.prayer == null ? null : reminder.prayer;
    final valueStyle = Theme.of(context).textTheme.titleMedium;

    String offsetLabel(int minutes) => minutes == 0
        ? l10n.atOnce
        : l10n.minutesShort(settings.number(minutes));

    Future<void> pickOffset() async {
      final picked = await showDialog<int>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(l10n.reminderOffset),
          children: [
            for (final minutes in _offsets)
              SimpleDialogOption(
                onPressed: () => Navigator.of(context).pop(minutes),
                child: Text(offsetLabel(minutes)),
              ),
          ],
        ),
      );
      if (picked != null) {
        await _save(ref, kind, (r) => r.copyWith(offset: picked));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (settings.prayer != null)
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.screenMargin,
            ),
            child: Wrap(
              spacing: AppSpacing.unit,
              children: [
                ChoiceChip(
                  label: Text(l10n.reminderFixed),
                  selected: prayer == null,
                  onSelected: (_) =>
                      _save(ref, kind, (r) => r.atMinute(r.minute)),
                ),
                for (final p in ReminderSetting.prayers[kind]!)
                  ChoiceChip(
                    label: Text(l10n.reminderAfter(l10n.prayerName(p))),
                    selected: prayer == p,
                    onSelected: (_) => _save(ref, kind, (r) => r.after(p)),
                  ),
              ],
            ),
          ),
        if (prayer == null)
          ListTile(
            title: Text(l10n.reminderTime),
            trailing: Text(
              l10n.clockTime(reminder.minute, settings),
              style: valueStyle,
            ),
            onTap: () async {
              final minute = await pickMinute(context, reminder.minute);
              if (minute != null) {
                await _save(ref, kind, (r) => r.atMinute(minute));
              }
            },
          )
        else ...[
          ListTile(
            title: Text(l10n.reminderOffset),
            trailing: Text(offsetLabel(reminder.offset), style: valueStyle),
            onTap: pickOffset,
          ),
          ListTile(
            title: Text(l10n.reminderToday),
            trailing: Text(
              l10n.timeOf(
                settings.reminderOn(kind, ref.watch(nowProvider)),
                settings,
              ),
              style: valueStyle,
            ),
          ),
        ],
      ],
    );
  }
}
