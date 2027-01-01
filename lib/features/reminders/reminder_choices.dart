import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/reminders/reminder_kinds.dart';
import 'package:adhkari/features/reminders/reminder_rules.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The switches of the introduction and of the one-time sheet. Nothing is
/// saved until the button under them is pressed.
class ReminderChoices extends ConsumerWidget {
  const ReminderChoices({
    required this.choice,
    required this.onChanged,
    super.key,
  });

  final ReminderChoice choice;
  final ValueChanged<ReminderChoice> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final content = ref.watch(contentProvider);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final showIcon = MediaQuery.sizeOf(context).width >= 360 || scale <= 1.3;

    final available = availableKinds(content);

    Widget row(
      IconData icon,
      String title,
      String subtitle,
      List<ReminderKind> group,
    ) {
      final value = choice.has(group);
      return SwitchListTile(
        contentPadding: const EdgeInsetsDirectional.symmetric(
          horizontal: 16,
          vertical: 2,
        ),
        secondary: showIcon ? IconTile(icon, selected: value, size: 40) : null,
        title: Text(title, style: Theme.of(context).textTheme.titleMedium),
        subtitle: Text(subtitle),
        value: value,
        onChanged: (on) => onChanged(choice.withGroup(group, on)),
      );
    }

    return ListGroup(
      children: [
        for (final kind in WirdKind.timed)
          if (content.has(kind))
            row(
              AppIcons.wird(kind),
              l10n.wirdName(kind),
              describeReminder(l10n, settings, kind),
              [ReminderKind.of(kind)],
            ),
        row(
          AppIcons.mosque,
          l10n.askPrayer,
          settings.prayer == null ? l10n.askPrayerCity : l10n.askPrayerNote,
          const [ReminderKind.prayerBefore, ReminderKind.prayerAt],
        ),
        if (available.contains(ReminderKind.afterPrayer))
          row(
            AppIcons.wird(WirdKind.afterPrayer),
            l10n.wirdName(WirdKind.afterPrayer),
            l10n.notifAfterAsk(settings.number(settings.afterPrayer.value)),
            const [ReminderKind.afterPrayer],
          ),
        row(AppIcons.myWird, l10n.notifMineAsk, l10n.notifMineAskNote, const [
          ReminderKind.myWird,
          ReminderKind.memorize,
        ]),
        row(
          AppIcons.sparkle,
          l10n.askDhikr,
          l10n.askDhikrNote(settings.number(ReminderPreset.many.dhikrPerDay)),
          const [ReminderKind.dhikr],
        ),
        if (available.contains(ReminderKind.dailyPicture))
          row(AppIcons.share, l10n.dailyPictures, l10n.dailyPicturesAsk, const [
            ReminderKind.dailyPicture,
            ReminderKind.weeklyPictures,
          ]),
        if (available.contains(ReminderKind.libraryNews))
          row(
            AppIcons.image,
            l10n.libraryNewsSwitch,
            l10n.libraryNewsNote,
            const [ReminderKind.libraryNews],
          ),
        row(
          AppIcons.note,
          l10n.msgSwitch,
          l10n.msgAskNote(l10n.clockTime(settings.message.minute, settings)),
          const [ReminderKind.note],
        ),
        row(AppIcons.calendar, l10n.fridayTitle, l10n.fridayNote, const [
          ReminderKind.friday,
        ]),
      ],
    );
  }
}
