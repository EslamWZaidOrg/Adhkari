import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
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

/// One card for each of the three reminders. Asks for the notification
/// permission only after a reminder is chosen.
class ReminderEditor extends ConsumerWidget {
  const ReminderEditor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final content = ref.watch(contentProvider);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    // The icon gives its room to the text on a narrow phone with large text.
    final showIcon = MediaQuery.sizeOf(context).width >= 360 || scale <= 1.3;
    final kinds = [
      for (final kind in WirdKind.timed)
        if (content.has(kind)) kind,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, kind) in kinds.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpacing.unit * 2),
          ListGroup(
            children: [
              SwitchListTile(
                contentPadding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                secondary: showIcon
                    ? IconTile(
                        AppIcons.wird(kind),
                        selected: settings.reminders[kind]!.enabled,
                      )
                    : null,
                title: Text(
                  l10n.wirdName(kind),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                subtitle: Text(describeReminder(l10n, settings, kind)),
                value: settings.reminders[kind]!.enabled,
                onChanged: (on) => _toggle(context, ref, kind, on),
              ),
              if (settings.reminders[kind]!.enabled)
                NavRow(
                  title: l10n.editReminderTime,
                  onTap: () => _edit(context, kind),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Future<void> _edit(BuildContext context, WirdKind kind) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (context) => _ReminderSheet(kind),
      );

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    WirdKind kind,
    bool on,
  ) async {
    final why = AppLocalizations.of(context).permissionWhy;
    if (on && !await ensureNotificationsAllowed(context, ref, why: why)) {
      return;
    }
    await _save(ref, kind, (r) => r.copyWith(enabled: on));
  }
}

/// The fixed time of a wird reminder, or the prayer it follows and how long
/// after.
String describeReminder(
  AppLocalizations l10n,
  AppSettings settings,
  WirdKind kind,
) {
  final reminder = settings.reminders[kind]!;
  final prayer = settings.prayer == null ? null : reminder.prayer;
  if (prayer == null) return l10n.clockTime(reminder.minute, settings);
  return '${l10n.reminderAfter(l10n.prayerName(prayer))} · '
      '${_offsetLabel(l10n, settings, reminder.offset)}';
}

/// Whether notifications may be shown. Asks when they may not, after saying
/// [why].
Future<bool> ensureNotificationsAllowed(
  BuildContext context,
  WidgetRef ref, {
  required String why,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final service = ref.read(reminderServiceProvider);
  if (await service.isAllowed()) return true;
  if (!context.mounted) return false;
  final agreed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(l10n.permissionTitle),
      content: Text(why),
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
  if (agreed != true) return false;
  final granted = await service.requestPermission();
  if (context.mounted) ref.invalidate(notificationsAllowedProvider);
  if (!granted) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.permissionDenied),
        action: SnackBarAction(
          label: l10n.openSettings,
          onPressed: service.openSettings,
        ),
      ),
    );
  }
  return granted;
}

/// The state of the system permission, as the notification center shows it.
final notificationsAllowedProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(reminderServiceProvider).isAllowed(),
);

String _offsetLabel(AppLocalizations l10n, AppSettings settings, int minutes) =>
    minutes == 0 ? l10n.atOnce : l10n.minutesShort(settings.number(minutes));

/// A fixed time, or some minutes after a prayer once a city is chosen.
class _ReminderSheet extends ConsumerWidget {
  const _ReminderSheet(this.kind);

  static const _offsets = [0, 5, 10, 15, 20, 30, 45, 60, 90, 120];

  final WirdKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final reminder = settings.reminders[kind]!;
    final prayer = settings.prayer == null ? null : reminder.prayer;

    Future<void> pickOffset() async {
      final picked = await showDialog<int>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(l10n.reminderOffset),
          children: [
            for (final minutes in _offsets)
              SimpleDialogOption(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
                onPressed: () => Navigator.of(context).pop(minutes),
                child: Text(_offsetLabel(l10n, settings, minutes)),
              ),
          ],
        ),
      );
      if (picked != null) {
        await _save(ref, kind, (r) => r.copyWith(offset: picked));
      }
    }

    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenMargin,
        0,
        AppSpacing.screenMargin,
        AppSpacing.unit * 3,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(l10n.wirdName(kind)),
          const SizedBox(height: AppSpacing.unit),
          if (settings.prayer != null) ...[
            Wrap(
              spacing: AppSpacing.unit,
              runSpacing: AppSpacing.unit,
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
            const SizedBox(height: AppSpacing.unit * 2),
          ],
          ListGroup(
            children: [
              if (prayer == null)
                NavRow(
                  icon: Icons.schedule_outlined,
                  title: l10n.reminderTime,
                  subtitle: l10n.clockTime(reminder.minute, settings),
                  onTap: () async {
                    final minute = await pickMinute(context, reminder.minute);
                    if (minute != null) {
                      await _save(ref, kind, (r) => r.atMinute(minute));
                    }
                  },
                )
              else ...[
                NavRow(
                  icon: Icons.more_time,
                  title: l10n.reminderOffset,
                  subtitle: _offsetLabel(l10n, settings, reminder.offset),
                  onTap: pickOffset,
                ),
                NavRow(
                  icon: Icons.schedule_outlined,
                  title: l10n.reminderToday,
                  subtitle: l10n.timeOf(
                    settings.reminderOn(kind, ref.watch(nowProvider)),
                    settings,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.unit * 2),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }
}
