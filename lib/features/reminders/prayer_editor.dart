import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/reminder_ask.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/reminders/reminder_section.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Turns [prayer] on or off, or all of the prayer notifications when it is
/// null. Turning on asks for the permission and, without one, for a city.
Future<void> togglePrayerAlert(
  BuildContext context,
  WidgetRef ref, {
  required bool on,
  PrayerTime? prayer,
}) async {
  final settings = ref.read(settingsProvider.notifier);
  if (!on) {
    await settings.change(
      (s) => s.copyWith(
        prayerAlerts: prayer == null
            ? s.prayerAlerts.copyWith(enabled: false)
            : s.prayerAlerts.withPrayer(prayer, false),
      ),
    );
    return;
  }
  final ask = ref.read(reminderAskProvider);
  final why = AppLocalizations.of(context).permissionWhyPrayer;
  if (!await ensureNotificationsAllowed(context, ref, why: why)) return;
  await ask.turnOnPrayerAlerts(only: prayer);
}

/// The notifications of the prayer times: before each prayer and at its time,
/// and for which prayers.
class PrayerEditor extends ConsumerWidget {
  const PrayerEditor({required this.open, required this.onOpen, super.key});

  /// See [ReminderSection.open].
  final bool open;
  final ValueChanged<bool> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final alerts = settings.prayerAlerts;
    final city = settings.prayer;
    final on = alerts.enabled && city != null;
    final times = city?.timesOn(ref.watch(nowProvider));
    String lead(int minutes) =>
        l10n.prayerAlertBefore(minutes, settings.number(minutes));
    Future<void> alert({bool? early, bool? atTime}) => ref
        .read(settingsProvider.notifier)
        .change(
          (s) => s.copyWith(
            prayerAlerts: s.prayerAlerts.withAlerts(
              early: early,
              atTime: atTime,
            ),
          ),
        );

    Future<void> pickLead() async {
      final picked = await showDialog<int>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text(l10n.prayerAlertWhen),
          children: [
            for (final minutes in PrayerAlerts.beforeChoices)
              ListTile(
                title: Text(lead(minutes)),
                selected: minutes == alerts.before,
                trailing: minutes == alerts.before
                    ? const Icon(AppIcons.check)
                    : null,
                onTap: () => Navigator.of(context).pop(minutes),
              ),
          ],
        ),
      );
      if (picked != null) {
        await ref
            .read(settingsProvider.notifier)
            .change(
              (s) => s.copyWith(
                prayerAlerts: s.prayerAlerts.copyWith(before: picked),
              ),
            );
      }
    }

    final chosen = alerts.prayers.length == PrayerAlerts.allPrayers.length
        ? l10n.allFivePrayers
        : l10n.prayersChosen(settings.number(alerts.prayers.length));
    return ReminderSection(
      icon: AppIcons.mosque,
      title: l10n.prayerAlertsSwitch,
      summary: city == null
          ? l10n.prayerAlertsNeedCity
          : [
              l10n.cityName(city.city),
              if (on) ...[
                chosen,
                if (alerts.early) lead(alerts.before),
                if (alerts.atTime) l10n.prayerAlertAtTime,
              ],
            ].join(' · '),
      value: on,
      onChanged: (value) => togglePrayerAlert(context, ref, on: value),
      open: open,
      onOpen: onOpen,
      details: [
        if (on) ...[
          SwitchListTile(
            contentPadding: const EdgeInsetsDirectional.symmetric(
              horizontal: 16,
            ),
            title: Text(l10n.notifBeforeSwitch),
            value: alerts.early,
            onChanged: (value) => alert(early: value),
          ),
          if (alerts.early)
            NavRow(
              icon: AppIcons.moreTime,
              title: l10n.prayerAlertWhen,
              subtitle: lead(alerts.before),
              onTap: pickLead,
            ),
          SwitchListTile(
            contentPadding: const EdgeInsetsDirectional.symmetric(
              horizontal: 16,
            ),
            title: Text(l10n.notifAtSwitch),
            value: alerts.atTime,
            onChanged: (value) => alert(atTime: value),
          ),
          for (final prayer in PrayerAlerts.allPrayers)
            CheckboxListTile(
              contentPadding: const EdgeInsetsDirectional.symmetric(
                horizontal: 16,
              ),
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(l10n.prayerName(prayer)),
              subtitle: Text(l10n.timeOf(times![prayer]!, settings)),
              value: alerts.prayers.contains(prayer),
              onChanged: (value) =>
                  togglePrayerAlert(context, ref, on: value!, prayer: prayer),
            ),
          NavRow(
            icon: AppIcons.city,
            title: l10n.changeCity,
            onTap: () => context.push(AppRoutes.cities),
          ),
          ReminderNote(l10n.prayerAlertsNote),
        ],
      ],
    );
  }
}
