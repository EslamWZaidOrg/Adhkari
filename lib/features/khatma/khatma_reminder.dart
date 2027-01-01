/// The one reminder a day of the khatma: at a time, or after a prayer.
library;

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/host.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/khatma/khatma_due.dart';
import 'package:adhkari/features/khatma/khatma_labels.dart';
import 'package:adhkari/features/khatma/khatma_providers.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/reminders/on_time.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// When the reminder comes next, or null when none is coming.
final nextKhatmaReminderProvider = FutureProvider.autoDispose<DateTime?>((
  ref,
) async {
  final settings = ref.watch(settingsProvider);
  ref.watch(khatmasProvider);
  final now = ref.watch(nowProvider);
  if (!settings.khatmaReminder.enabled) return null;
  return _nextReminder(
    ref.read(databaseProvider),
    settings,
    now,
    () => ref.read(quranProvider.future),
  );
});

Future<DateTime?> _nextReminder(
  AppDatabase db,
  AppSettings settings,
  DateTime now,
  Future<QuranText> Function() quran,
) async {
  final due = await khatmaDue(db, settings, now, quran);
  return due == null
      ? null
      : nextKhatmaReminder(now, settings, from: due.from, done: due.done);
}

String _nextLine(
  AppLocalizations l10n,
  AppSettings settings,
  DateTime now,
  DateTime at,
) {
  final time = l10n.timeOf(at, settings);
  final day = dayKey(at);
  return day == dayKey(now)
      ? l10n.khatmaNextToday(time)
      : day == dayKey(DateTime(now.year, now.month, now.day + 1))
      ? l10n.khatmaNextTomorrow(time)
      : l10n.khatmaNextOn(l10n.dayName(settings, day), time);
}

/// Switches the reminder on with what it needs: the permission to notify, and
/// then the one that lets it come on time. False when notifications stay off.
Future<bool> _switchOn(
  BuildContext context,
  WidgetRef ref, {
  int? minute,
}) async {
  final why = AppLocalizations.of(context).khatmaReminderWhy;
  if (!await ensureNotificationsAllowed(context, ref, why: why)) return false;
  if (!context.mounted) return false;
  await ref
      .read(settingsProvider.notifier)
      .change(
        (s) => s.copyWith(
          khatmaReminder:
              (minute == null
                      ? s.khatmaReminder
                      : s.khatmaReminder.atMinute(minute))
                  .copyWith(enabled: true),
        ),
      );
  if (context.mounted && !isIOS) await askExactAlarms(context, ref);
  return true;
}

/// Says when the reminder comes next.
Future<void> _tellNext(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final settings = ref.read(settingsProvider);
  final now = ref.read(clockProvider)();
  final next = await _nextReminder(
    ref.read(databaseProvider),
    settings,
    now,
    () => ref.read(quranProvider.future),
  );
  if (next == null) return;
  messenger.showSnackBar(
    SnackBar(content: Text(_nextLine(l10n, settings, now, next))),
  );
}

/// Right after a khatma started: offers its reminder there and then, or says
/// when it comes if it is on already.
Future<void> offerKhatmaReminder(BuildContext context, WidgetRef ref) async {
  final settings = ref.read(settingsProvider);
  final reminder = settings.khatmaReminder;
  if (reminder.enabled) return _tellNext(context, ref);
  final l10n = AppLocalizations.of(context);
  // 0 is the time offered, 1 another one.
  final picked = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) {
      final theme = Theme.of(context).textTheme;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.fromSTEB(24, 0, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.khatmaOfferTitle, style: theme.titleLarge),
              const SizedBox(height: 8),
              Text(l10n.khatmaOfferBody),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.pop(context, 0),
                child: Text(
                  l10n.khatmaOfferYes(
                    l10n.clockTime(reminder.minute, settings),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.pop(context, 1),
                child: Text(l10n.khatmaOfferOther),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.notNow),
              ),
            ],
          ),
        ),
      );
    },
  );
  if (picked == null || !context.mounted) return;
  int? minute;
  if (picked == 1) {
    minute = await pickMinute(context, reminder.minute);
    if (minute == null || !context.mounted) return;
  }
  if (!await _switchOn(context, ref, minute: minute)) return;
  if (context.mounted) await _tellNext(context, ref);
}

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
    final next = ref.watch(nextKhatmaReminderProvider).value;

    return ListGroup(
      children: [
        ReminderRow(
          icon: AppIcons.bell,
          name: l10n.khatmaReminder,
          time: reminder.enabled && settings.muted
              ? l10n.allMuted
              : prayer != null && settings.prayer == null
              ? l10n.khatmaReminderNeedCity
              : reminder.enabled && next != null
              ? _nextLine(l10n, settings, ref.watch(nowProvider), next)
              : prayer == null
              ? l10n.clockTime(reminder.minute, settings)
              : l10n.khatmaReminderAfter(l10n.prayerName(prayer)),
          on: reminder.enabled,
          onChanged: (on) async {
            if (!on) return save(reminder.copyWith(enabled: false));
            if (await _switchOn(context, ref) && context.mounted) {
              await _tellNext(context, ref);
            }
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
