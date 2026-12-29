import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/reminders/reminder_rules.dart';
import 'package:adhkari/features/share_today/share_pick.dart';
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

    Widget row(
      IconData icon,
      String title,
      String subtitle,
      bool value,
      ValueChanged<bool> onChanged,
    ) => SwitchListTile(
      contentPadding: const EdgeInsetsDirectional.symmetric(
        horizontal: 16,
        vertical: 2,
      ),
      secondary: showIcon ? IconTile(icon, selected: value, size: 40) : null,
      title: Text(title, style: Theme.of(context).textTheme.titleMedium),
      subtitle: Text(subtitle),
      value: value,
      onChanged: onChanged,
    );

    return ListGroup(
      children: [
        for (final kind in WirdKind.timed)
          if (content.has(kind))
            row(
              AppIcons.wird(kind),
              l10n.wirdName(kind),
              describeReminder(l10n, settings, kind),
              choice.wirds.contains(kind),
              (on) => onChanged(
                choice.copyWith(
                  wirds: on
                      ? {...choice.wirds, kind}
                      : choice.wirds.difference({kind}),
                ),
              ),
            ),
        row(
          AppIcons.sparkle,
          l10n.askDhikr,
          l10n.askDhikrNote(settings.number(settings.nudges.perDay)),
          choice.dhikr,
          (on) => onChanged(choice.copyWith(dhikr: on)),
        ),
        if (dailySharePool(content).isNotEmpty)
          row(
            AppIcons.share,
            l10n.dailyPictures,
            l10n.dailyPicturesAsk,
            choice.pictures,
            (on) => onChanged(choice.copyWith(pictures: on)),
          ),
        row(
          AppIcons.note,
          l10n.msgSwitch,
          l10n.msgAskNote(l10n.clockTime(settings.message.minute, settings)),
          choice.message,
          (on) => onChanged(choice.copyWith(message: on)),
        ),
        row(
          AppIcons.mosque,
          l10n.askPrayer,
          settings.prayer == null ? l10n.askPrayerCity : l10n.askPrayerNote,
          choice.prayer,
          (on) => onChanged(choice.copyWith(prayer: on)),
        ),
      ],
    );
  }
}
