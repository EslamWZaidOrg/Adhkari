/// The one reminder a day of the khatma: at a time, or after a prayer.
library;

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class KhatmaReminderGroup extends ConsumerWidget {
  const KhatmaReminderGroup({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final reminder = settings.khatmaReminder;
    final controller = ref.read(settingsProvider.notifier);
    Future<void> save(ReminderSetting next) =>
        controller.change((s) => s.copyWith(khatmaReminder: next));
    final prayer = reminder.prayer;

    return ListGroup(
      children: [
        ReminderRow(
          icon: AppIcons.bell,
          name: l10n.khatmaReminder,
          time: prayer == null
              ? l10n.clockTime(reminder.minute, settings)
              : settings.prayer == null
              ? l10n.khatmaReminderNeedCity
              : l10n.khatmaReminderAfter(l10n.prayerName(prayer)),
          on: reminder.enabled,
          onChanged: (on) async {
            if (on &&
                !await ensureNotificationsAllowed(
                  context,
                  ref,
                  why: l10n.seasonWhy,
                )) {
              return;
            }
            await save(reminder.copyWith(enabled: on));
          },
          onEdit: () => _edit(context, reminder, save),
        ),
      ],
    );
  }

  Future<void> _edit(
    BuildContext context,
    ReminderSetting reminder,
    Future<void> Function(ReminderSetting) save,
  ) async {
    final l10n = AppLocalizations.of(context);
    final router = GoRouter.of(context);
    // 0 is the set time; the others are the prayers in order.
    final picked = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.khatmaReminder),
        children: [
          for (final (i, label) in [
            l10n.khatmaReminderAtTime,
            for (final p in PrayerAlerts.allPrayers)
              l10n.khatmaReminderAfter(l10n.prayerName(p)),
          ].indexed)
            ListTile(
              title: Text(label),
              onTap: () => Navigator.pop(context, i),
            ),
        ],
      ),
    );
    if (picked == null || !context.mounted) return;
    if (picked == 0) {
      final minute = await pickMinute(context, reminder.minute);
      if (minute != null) await save(reminder.atMinute(minute));
      return;
    }
    final prayer = PrayerAlerts.allPrayers.elementAt(picked - 1);
    final hasCity = ProviderScope.containerOf(context)
        .read(settingsProvider)
        .prayer;
    await save(reminder.after(prayer));
    if (hasCity == null) await router.push<void>(AppRoutes.cities);
  }
}
