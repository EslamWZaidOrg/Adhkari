import 'package:adhkari/core/host.dart';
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

/// The three wird reminders in one card: a switch for each with its time, and
/// a button to change it once it is on. Asks for the notification permission
/// only after a reminder is chosen.
class ReminderEditor extends ConsumerWidget {
  const ReminderEditor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final content = ref.watch(contentProvider);
    final theme = Theme.of(context).textTheme;
    final kinds = [
      for (final kind in WirdKind.timed)
        if (content.has(kind)) kind,
    ];

    Widget row(WirdKind kind) => ReminderRow(
      icon: AppIcons.wird(kind),
      name: l10n.wirdName(kind),
      time: describeReminder(l10n, settings, kind),
      on: settings.reminders[kind]!.enabled,
      onChanged: (on) => _toggle(context, ref, kind, on),
      onEdit: () => _edit(context, kind),
    );

    return ListGroup(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(l10n.wirdReminders, style: theme.titleMedium),
              ),
              const SizedBox(height: 4),
              Text(
                isIOS ? l10n.remindersNoteIos : l10n.remindersNote,
                style: theme.bodySmall,
              ),
            ],
          ),
        ),
        for (final kind in kinds) ...[
          row(kind),
          if (settings.reminders[kind]!.enabled) _AgainRow(kind),
        ],
      ],
    );
  }

  Future<void> _edit(BuildContext context, WirdKind kind) => showAppSheet<void>(
    context: context,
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

/// The offer of a second reminder under an enabled one, and what was chosen.
class _AgainRow extends ConsumerWidget {
  const _AgainRow(this.kind);

  final WirdKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final again = settings.reminders[kind]!.again;
    String minutes(int n) => l10n.remMinutes(n, settings.number(n));

    Future<void> pick() async {
      final picked = await showDialog<int>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(l10n.remAgainRow),
          children: [
            for (final n in [...ReminderSetting.againChoices, 0])
              ListTile(
                title: Text(
                  n == 0 ? l10n.remAgainNone : l10n.remAgainAfter(minutes(n)),
                ),
                selected: n == again,
                trailing: n == again ? const Icon(AppIcons.check) : null,
                onTap: () => Navigator.of(context).pop(n),
              ),
          ],
        ),
      );
      if (picked != null) {
        await _save(ref, kind, (r) => r.copyWith(again: picked));
      }
    }

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 8, 4),
        child: TextButton(
          onPressed: pick,
          child: Text(
            again == 0 ? l10n.remAgainRow : l10n.remAgainSet(minutes(again)),
            // Three rows have the same words: a screen reader needs the wird.
            semanticsLabel:
                '${l10n.wirdName(kind)}: '
                '${again == 0 ? l10n.remAgainRow : l10n.remAgainSet(minutes(again))}',
          ),
        ),
      ),
    );
  }
}

/// One reminder of a card: a switch with its time, and a button to change the
/// time once it is on.
class ReminderRow extends StatelessWidget {
  const ReminderRow({
    required this.icon,
    required this.name,
    required this.time,
    required this.on,
    required this.onChanged,
    required this.onEdit,
    super.key,
  });

  final IconData icon;
  final String name;
  final String time;
  final bool on;
  final ValueChanged<bool> onChanged;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    // With large text the button to change the time goes under the switch.
    final stacked = MediaQuery.textScalerOf(context).scale(14) / 14 > 1.3;
    final showIcon = MediaQuery.sizeOf(context).width >= 360;
    final edit = '${l10n.editReminderTime}: $name';
    void toggle() => onChanged(!on);
    // The icon, the name and the time: together they are the switch for a
    // screen reader, so that the button to change the time can stand
    // between them and the thumb, which stays in line with the others.
    final label = Semantics(
      container: true,
      toggled: on,
      label: '$name، $time',
      onTap: toggle,
      excludeSemantics: true,
      child: InkWell(
        onTap: toggle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 4, 8),
            child: Row(
              children: [
                if (showIcon) ...[
                  IconTile(icon, selected: on, size: 40),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: theme.bodyLarge),
                      Text(time, style: theme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final row = Row(
      children: [
        Expanded(child: label),
        if (on && !stacked)
          IconButton(
            onPressed: onEdit,
            tooltip: edit,
            color: context.colors.gold,
            icon: const Icon(AppIcons.edit, size: AppIconSize.inline),
          ),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, end: 16),
          child: ExcludeSemantics(
            child: Switch(value: on, onChanged: onChanged),
          ),
        ),
      ],
    );
    if (!stacked || !on) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4, bottom: 4),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Semantics(
              container: true,
              label: edit,
              excludeSemantics: true,
              button: true,
              onTap: onEdit,
              child: TextButton(
                onPressed: onEdit,
                child: Text(l10n.editReminderTime),
              ),
            ),
          ),
        ),
      ],
    );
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
                  icon: AppIcons.clock,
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
                  icon: AppIcons.moreTime,
                  title: l10n.reminderOffset,
                  subtitle: _offsetLabel(l10n, settings, reminder.offset),
                  onTap: pickOffset,
                ),
                NavRow(
                  icon: AppIcons.clock,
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
