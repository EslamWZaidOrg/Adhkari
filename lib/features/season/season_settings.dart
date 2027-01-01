import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

Future<void> saveSeasons(
  WidgetRef ref,
  SeasonSettings Function(SeasonSettings) edit,
) => ref
    .read(settingsProvider.notifier)
    .change((s) => s.copyWith(seasons: edit(s.seasons)));

/// A reminder of a season with its switch. Turning it on asks for the
/// permission of the notifications.
class SeasonSwitch extends ConsumerWidget {
  const SeasonSwitch({
    required this.title,
    required this.value,
    required this.edit,
    this.note,
    this.why,
    super.key,
  });

  /// Said when the permission is asked for. That of the seasons without it.
  final String? why;
  final String title;
  final String? note;
  final bool value;
  final SeasonSettings Function(SeasonSettings, bool) edit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final note = this.note;
    return SwitchListTile(
      contentPadding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
      title: Text(title),
      subtitle: note == null ? null : Text(note),
      value: value,
      onChanged: (on) async {
        if (on &&
            !await ensureNotificationsAllowed(
              context,
              ref,
              why: why ?? l10n.seasonWhy,
            )) {
          return;
        }
        await saveSeasons(ref, (s) => edit(s, on));
      },
    );
  }
}

/// How many minutes before fajr or maghrib a reminder comes.
class SeasonMinutes extends ConsumerWidget {
  const SeasonMinutes({
    required this.chosen,
    required this.choices,
    required this.edit,
    super.key,
  });

  final int chosen;
  final List<int> choices;
  final SeasonSettings Function(SeasonSettings, int) edit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    String lead(int minutes) => l10n.seasonBefore(settings.number(minutes));
    return NavRow(
      icon: AppIcons.moreTime,
      title: l10n.seasonWhen,
      subtitle: lead(chosen),
      onTap: () async {
        final picked = await showDialog<int>(
          context: context,
          builder: (context) => SimpleDialog(
            title: Text(l10n.seasonWhen),
            children: [
              for (final n in choices)
                ListTile(
                  title: Text(lead(n)),
                  selected: n == chosen,
                  trailing: n == chosen ? const Icon(AppIcons.check) : null,
                  onTap: () => Navigator.of(context).pop(n),
                ),
            ],
          ),
        );
        if (picked != null) await saveSeasons(ref, (s) => edit(s, picked));
      },
    );
  }
}

/// The reminder before the maghrib of Friday, in the settings of the seasons
/// and beside the other Friday reminder in the notification center.
List<Widget> fridayMaghribRows(AppLocalizations l10n, SeasonSettings seasons) =>
    [
      SeasonSwitch(
        title: l10n.seasonFridaySwitch,
        note: l10n.seasonFridaySwitchNote,
        value: seasons.friday,
        edit: (s, on) => s.copyWith(friday: on, fridayAsked: true),
      ),
      if (seasons.friday)
        SeasonMinutes(
          chosen: seasons.fridayBefore,
          choices: SeasonSettings.fridayChoices,
          edit: (s, n) => s.copyWith(fridayBefore: n),
        ),
    ];

/// Suhoor, imsak and iftar, each with its minutes.
List<Widget> ramadanRows(AppLocalizations l10n, SeasonSettings seasons) => [
  SeasonSwitch(
    title: l10n.seasonSuhoorSwitch,
    value: seasons.suhoor,
    edit: (s, on) => s.copyWith(suhoor: on, ramadanAsked: true),
  ),
  if (seasons.suhoor)
    SeasonMinutes(
      chosen: seasons.suhoorBefore,
      choices: SeasonSettings.suhoorChoices,
      edit: (s, n) => s.copyWith(suhoorBefore: n),
    ),
  SeasonSwitch(
    title: l10n.remImsakSwitch,
    note: l10n.remImsakNote,
    value: seasons.imsak,
    edit: (s, on) => s.copyWith(imsak: on),
  ),
  if (seasons.imsak)
    SeasonMinutes(
      chosen: seasons.imsakBefore,
      choices: SeasonSettings.imsakChoices,
      edit: (s, n) => s.copyWith(imsakBefore: n),
    ),
  SeasonSwitch(
    title: l10n.seasonIftarSwitch,
    value: seasons.iftar,
    edit: (s, on) => s.copyWith(iftar: on, ramadanAsked: true),
  ),
  if (seasons.iftar)
    SeasonMinutes(
      chosen: seasons.iftarBefore,
      choices: SeasonSettings.iftarChoices,
      edit: (s, n) => s.copyWith(iftarBefore: n),
    ),
];

/// The occasions and the fasting, as one group of the notification center.
class OccasionReminders extends ConsumerWidget {
  const OccasionReminders({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final seasons = settings.seasons;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Off with the cards of the seasons, as in the settings.
        if (seasons.enabled) ...[
          ListGroup(
            children: [
              ...fridayMaghribRows(l10n, seasons),
              ...ramadanRows(l10n, seasons),
              if (seasons.anyReminder && settings.prayer == null)
                Padding(
                  padding: const EdgeInsetsDirectional.all(16),
                  child: Text(
                    l10n.seasonNeedCity,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.unit * 2),
        ],
        ListGroup(
          children: [
            SeasonSwitch(
              title: l10n.remFastMonThu,
              why: l10n.permissionWhyNudges,
              value: seasons.mondayThursday,
              edit: (s, on) => s.copyWith(mondayThursday: on),
            ),
            SeasonSwitch(
              title: l10n.remFastWhiteSwitch,
              note: l10n.remFastWhiteNote,
              why: l10n.permissionWhyNudges,
              value: seasons.whiteDays,
              edit: (s, on) => s.copyWith(whiteDays: on),
            ),
            if (seasons.anyFasting)
              NavRow(
                icon: AppIcons.clock,
                title: l10n.remFastTime,
                subtitle: l10n.clockTime(seasons.fastingMinute, settings),
                onTap: () async {
                  final minute = await pickMinute(
                    context,
                    seasons.fastingMinute,
                  );
                  if (minute != null) {
                    await saveSeasons(
                      ref,
                      (s) => s.copyWith(fastingMinute: minute),
                    );
                  }
                },
              ),
          ],
        ),
      ],
    );
  }
}

/// The seasons in the settings: the card, and each reminder with its minutes.
class SeasonSettingsSection extends ConsumerWidget {
  const SeasonSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final seasons = settings.seasons;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.unit * 2),
        SectionHeader(l10n.seasonSection),
        const SizedBox(height: 4),
        ListGroup(
          children: [
            SwitchListTile(
              contentPadding: const EdgeInsetsDirectional.symmetric(
                horizontal: 16,
              ),
              title: Text(l10n.seasonSwitch),
              subtitle: Text(l10n.seasonSwitchNote),
              value: seasons.enabled,
              onChanged: (on) =>
                  saveSeasons(ref, (s) => s.copyWith(enabled: on)),
            ),
            if (seasons.enabled) ...[
              ...ramadanRows(l10n, seasons),
              ...fridayMaghribRows(l10n, seasons),
              if (seasons.anyReminder &&
                  (settings.prayer == null || settings.muted))
                Padding(
                  padding: const EdgeInsetsDirectional.all(16),
                  child: Text(
                    settings.muted ? l10n.allMuted : l10n.seasonNeedCity,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
            ],
          ],
        ),
      ],
    );
  }
}
