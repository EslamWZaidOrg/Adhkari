import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The daily note of the app: what it is, a switch and a time.
class MessageEditor extends ConsumerWidget {
  const MessageEditor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final message = settings.message;

    Future<void> save({bool? on, int? minute}) => ref
        .read(settingsProvider.notifier)
        .change(
          (s) => s.copyWith(
            message: s.message.copyWith(enabled: on, minute: minute),
          ),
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
                child: Text(l10n.msgSwitch, style: theme.titleMedium),
              ),
              const SizedBox(height: 4),
              Text(l10n.msgNote, style: theme.bodySmall),
            ],
          ),
        ),
        ReminderRow(
          icon: AppIcons.note,
          name: l10n.msgEveryDay,
          time: l10n.clockTime(message.minute, settings),
          on: message.enabled,
          onChanged: (on) async {
            final why = l10n.permissionWhyNudges;
            if (on &&
                !await ensureNotificationsAllowed(context, ref, why: why)) {
              return;
            }
            await save(on: on);
          },
          onEdit: () async {
            final minute = await pickMinute(context, message.minute);
            if (minute != null) await save(minute: minute);
          },
        ),
      ],
    );
  }
}
