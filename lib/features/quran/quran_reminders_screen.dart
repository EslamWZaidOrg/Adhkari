/// Every notification about the Quran in one place: the daily reading, the
/// khatma and the reviews of memorizing.
library;

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/khatma.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/khatma/khatma_providers.dart';
import 'package:adhkari/features/khatma/khatma_reminder.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class QuranRemindersScreen extends ConsumerWidget {
  const QuranRemindersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final khatmas = ref.watch(khatmasProvider).value;
    const gap = SizedBox(height: 16);

    Widget row(
      IconData icon,
      String name,
      ExtraReminder reminder,
      AppSettings Function(AppSettings, ExtraReminder) store,
    ) {
      Future<void> save(ExtraReminder next) =>
          controller.change((s) => store(s, next));
      return ListGroup(
        children: [
          ReminderRow(
            icon: icon,
            name: name,
            time: l10n.clockTime(reminder.value, settings),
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
            onEdit: () async {
              final minute = await pickMinute(context, reminder.value);
              if (minute != null) await save(reminder.copyWith(value: minute));
            },
          ),
        ],
      );
    }

    Widget note(String words) => Padding(
      padding: const EdgeInsetsDirectional.only(top: 4, start: 4, end: 4),
      child: Text(words, style: theme.bodySmall),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.qhReminders)),
      body: ListView(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screenMargin,
          8,
          AppSpacing.screenMargin,
          16 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          if (settings.muted) ...[
            ListGroup(
              children: [
                NavRow(
                  icon: AppIcons.bellOff,
                  title: l10n.qhMuted,
                  onTap: () =>
                      controller.change((s) => s.copyWith(muted: false)),
                ),
              ],
            ),
            gap,
          ],
          row(
            AppIcons.quran,
            l10n.qhDaily,
            settings.quranReminder,
            (s, r) => s.copyWith(quranReminder: r),
          ),
          note(l10n.qhDailyNote),
          gap,
          const KhatmaReminderGroup(),
          // It only rings while a khatma runs.
          if (khatmas != null && !khatmas.any((k) => k.running)) ...[
            note(l10n.qhKhatmaNone),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => context.push(AppRoutes.khatmaNew),
                child: Text(l10n.khatmaStartCard),
              ),
            ),
          ],
          gap,
          row(
            AppIcons.memorize,
            l10n.qhReview,
            settings.memorizeReminder,
            (s, r) => s.copyWith(memorizeReminder: r),
          ),
          note(l10n.qhReviewNote),
        ],
      ),
    );
  }
}
