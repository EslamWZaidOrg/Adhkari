import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

Future<bool> _allowed(BuildContext context, WidgetRef ref) =>
    ensureNotificationsAllowed(
      context,
      ref,
      why: AppLocalizations.of(context).permissionWhyNudges,
    );

/// The after-prayer adhkar, some minutes after each prayer. It needs a city.
class AfterPrayerEditor extends ConsumerWidget {
  const AfterPrayerEditor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    if (!ref.watch(contentProvider).has(WirdKind.afterPrayer)) {
      return const SizedBox.shrink();
    }
    final reminder = settings.afterPrayer;
    final city = settings.prayer != null;
    Future<void> save(ExtraReminder next) => ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(afterPrayer: next));

    return ListGroup(
      children: [
        ReminderRow(
          icon: AppIcons.wird(WirdKind.afterPrayer),
          name: l10n.wirdName(WirdKind.afterPrayer),
          time: city
              ? l10n.notifAfterRow(settings.number(reminder.value))
              : l10n.notifAfterNoCity,
          on: reminder.enabled && city,
          onChanged: (on) async {
            final router = GoRouter.of(context);
            if (on && !await _allowed(context, ref)) return;
            await save(reminder.copyWith(enabled: on));
            if (on && !city) await router.push<void>(AppRoutes.cities);
          },
          onEdit: () async {
            final picked = await showDialog<int>(
              context: context,
              builder: (context) => SimpleDialog(
                title: Text(l10n.notifAfterWhen),
                children: [
                  for (final minutes in ExtraReminder.afterPrayerChoices)
                    ListTile(
                      title: Text(l10n.minutesShort(settings.number(minutes))),
                      selected: minutes == reminder.value,
                      trailing: minutes == reminder.value
                          ? const Icon(AppIcons.check)
                          : null,
                      onTap: () => Navigator.of(context).pop(minutes),
                    ),
                ],
              ),
            );
            if (picked != null) await save(reminder.copyWith(value: picked));
          },
        ),
      ],
    );
  }
}

/// The daily reminders of the user's own wird and of the reviews.
class PersonalEditor extends ConsumerWidget {
  const PersonalEditor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);

    Widget row(
      IconData icon,
      String name,
      ExtraReminder reminder,
      AppSettings Function(AppSettings, ExtraReminder) store,
    ) {
      Future<void> save(ExtraReminder next) =>
          controller.change((s) => store(s, next));
      return ReminderRow(
        icon: icon,
        name: name,
        time: l10n.clockTime(reminder.value, settings),
        on: reminder.enabled,
        onChanged: (on) async {
          if (on && !await _allowed(context, ref)) return;
          await save(reminder.copyWith(enabled: on));
        },
        onEdit: () async {
          final minute = await pickMinute(context, reminder.value);
          if (minute != null) await save(reminder.copyWith(value: minute));
        },
      );
    }

    return ListGroup(
      children: [
        row(
          AppIcons.myWird,
          l10n.notifMyWirdRow,
          settings.myWirdReminder,
          (s, r) => s.copyWith(myWirdReminder: r),
        ),
        row(
          AppIcons.memorize,
          l10n.notifMemoRow,
          settings.memorizeReminder,
          (s, r) => s.copyWith(memorizeReminder: r),
        ),
      ],
    );
  }
}
