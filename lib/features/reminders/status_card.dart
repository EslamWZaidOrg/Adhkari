import 'package:adhkari/core/host.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/sync.dart';
import 'package:adhkari/features/reminders/message_planner.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/reminders/nudge_planner.dart';
import 'package:adhkari/features/reminders/on_time.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/reminders/reminder_planner.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/features/reminders/share_planner.dart';
import 'package:adhkari/features/reminders/season_planner.dart';
import 'package:adhkari/features/reminders/voice/voice_plan.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Whether the battery saving of the phone leaves the app alone, or null when
/// the phone does not say.
final batteryUnrestrictedProvider = FutureProvider.autoDispose<bool?>((
  ref,
) async {
  try {
    if (isIOS) return null;
    return await ref.watch(platformProvider).ignoresBatteryLimits();
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
});

/// The next three notifications, from the same plan that is scheduled.
final nextNotificationsProvider = FutureProvider.autoDispose<List<Planned>>((
  ref,
) async {
  final settings = ref.watch(settingsProvider);
  final content = ref.watch(contentProvider);
  final now = ref.watch(nowProvider);
  final facts = await loadReminderFacts(
    db: ref.watch(databaseProvider),
    settings: settings,
    content: content,
    now: now,
  );
  return upcoming(
    planAll(now: now, settings: settings, content: content, facts: facts),
    now,
  ).take(3).toList();
});

/// What really happens on this phone: what Android allows, what comes next,
/// and a way to try it.
class NotificationStatusCard extends ConsumerWidget {
  const NotificationStatusCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final allowed = ref.watch(notificationsAllowedProvider).value;
    // An iPhone has no such permission: nothing to say.
    final exact = isIOS ? null : ref.watch(exactAlarmsAllowedProvider).value;
    final battery = ref.watch(batteryUnrestrictedProvider).value;
    final next = ref.watch(nextNotificationsProvider).value;
    final prayers = settings.prayerAlerts.enabled && settings.prayer != null;
    const gap = SizedBox(height: AppSpacing.unit * 1.5);

    Future<void> say(Future<void> Function() send, String text) async {
      final messenger = ScaffoldMessenger.of(context);
      await send();
      messenger.showSnackBar(SnackBar(content: Text(text)));
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(l10n.notifStatusTitle, style: theme.titleMedium),
          ),
          if (allowed != null) ...[
            gap,
            _Line(
              ok: allowed,
              text: allowed ? l10n.troubleStatusOn : l10n.troubleStatusOff,
              details: [if (!allowed) l10n.nothingArrives],
              action: allowed ? null : l10n.allow,
              onAction: () async {
                final service = ref.read(reminderServiceProvider);
                final container = ProviderScope.containerOf(
                  context,
                  listen: false,
                );
                // Android stops asking after two refusals: then the settings.
                if (!await service.requestPermission()) {
                  await service.openSettings();
                }
                container.invalidate(notificationsAllowedProvider);
                await container.read(syncProvider)();
              },
            ),
          ],
          if (exact != null) ...[
            gap,
            if (!exact && prayers)
              _Line(
                ok: false,
                text: l10n.onTimeTitle,
                details: [l10n.onTimeBody],
                action: l10n.onTimeAllow,
                onAction: () => allowExactAlarms(ref),
              )
            else
              _Line(
                ok: exact,
                text: exact ? l10n.notifExactOn : l10n.notifExactOff,
                action: exact ? null : l10n.notifExactFix,
                onAction: () => allowExactAlarms(ref),
              ),
          ],
          if (battery != null) ...[
            gap,
            _Line(
              ok: battery,
              text: battery ? l10n.notifBatteryOk : l10n.notifBatteryOff,
              action: battery ? null : l10n.notifBatteryFix,
              onAction: () async {
                final messenger = ScaffoldMessenger.of(context);
                if (!await ref.read(platformProvider).openBatterySettings()) {
                  messenger.showSnackBar(
                    SnackBar(content: Text(l10n.batteryUnavailable)),
                  );
                }
              },
            ),
          ],
          if (next != null && !settings.muted) ...[
            const Divider(height: AppSpacing.unit * 4),
            Semantics(
              header: true,
              child: Text(l10n.notifNextTitle, style: theme.titleSmall),
            ),
            if (next.isEmpty)
              Text(l10n.notifNextNone, style: theme.bodySmall)
            else
              for (final item in next) _Next(item),
          ],
          if (allowed ?? false) ...[
            gap,
            Wrap(
              spacing: AppSpacing.unit,
              runSpacing: AppSpacing.unit,
              children: [
                FilledButton.tonal(
                  onPressed: () => say(
                    () => ref.read(reminderServiceProvider).sendTest(l10n),
                    l10n.testSent,
                  ),
                  child: Text(l10n.sendTest, textAlign: TextAlign.center),
                ),
                OutlinedButton(
                  onPressed: () => say(
                    () => ref.read(reminderServiceProvider).scheduleTest(l10n),
                    l10n.notifTestLaterSent,
                  ),
                  child: Text(l10n.notifTestLater, textAlign: TextAlign.center),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// One thing the phone allows or not, with the way to fix it.
class _Line extends StatelessWidget {
  const _Line({
    required this.ok,
    required this.text,
    required this.action,
    required this.onAction,
    this.details = const [],
  });

  final bool ok;
  final String text;
  final List<String> details;

  /// Null when there is nothing to fix.
  final String? action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              ok ? AppIcons.checkCircle : AppIcons.blocked,
              color: context.colors.gold,
              size: AppIconSize.inline,
            ),
            const SizedBox(width: AppSpacing.unit),
            Expanded(child: Text(text)),
          ],
        ),
        for (final line in details)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 4),
            child: Text(line, style: theme.bodySmall),
          ),
        if (action != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit),
            child: OutlinedButton(
              onPressed: onAction,
              child: Text(action!, textAlign: TextAlign.center),
            ),
          ),
      ],
    );
  }
}

/// A coming notification: what it is and when.
class _Next extends ConsumerWidget {
  const _Next(this.item);

  final Planned item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final now = ref.watch(nowProvider);
    final time = l10n.timeOf(item.at, settings);
    final day = dayKey(item.at);
    final when = day == dayKey(now)
        ? l10n.notifToday(time)
        : day == addDays(dayKey(now), 1)
        ? l10n.notifTomorrow(time)
        : l10n.notifOnDay(
            MaterialLocalizations.of(context).formatShortMonthDay(item.at),
            time,
          );
    final name = switch (item.source) {
      final PlannedReminder r => l10n.wirdName(r.kind),
      PlannedAgain(:final kind) => l10n.wirdName(kind),
      PlannedFasting() => l10n.remFastTitle,
      final PlannedPrayer p =>
        p.early
            ? l10n.notifNextBefore(l10n.prayerName(p.prayer))
            : l10n.notifNextAt(l10n.prayerName(p.prayer)),
      AfterPrayerDue(:final prayer) => l10n.notifNextAfter(
        l10n.prayerName(prayer),
      ),
      PlannedSeason(:final kind) => switch (kind) {
        SeasonReminder.suhoor => l10n.seasonSuhoorSwitch,
        SeasonReminder.iftar => l10n.seasonIftarSwitch,
        SeasonReminder.friday => l10n.seasonFridaySwitch,
        SeasonReminder.imsak => l10n.remImsakSwitch,
      },
      MyWirdDue() => l10n.notifMyWirdRow,
      ReviewsDue() => l10n.notifMemoRow,
      QuranDue() => l10n.qhDaily,
      PlannedShare() => l10n.notifNextPicture,
      PlannedMessage() => l10n.msgSwitch,
      PlannedNudge(dhikr: null) => l10n.fridayTitle,
      VoiceDue() => l10n.voiceChannel,
      _ => l10n.notifNextDhikr,
    };
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit),
      child: MergeSemantics(
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: AppSpacing.unit,
          children: [
            Text(name, style: theme.bodyMedium),
            Text(
              when,
              style: theme.bodySmall?.copyWith(
                color: context.colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
