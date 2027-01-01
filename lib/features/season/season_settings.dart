import 'package:adhkari/app/icons.dart';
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

/// The seasons in the settings: the card, and each reminder with its minutes.
class SeasonSettingsSection extends ConsumerWidget {
  const SeasonSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final seasons = settings.seasons;
    String lead(int minutes) => l10n.seasonBefore(settings.number(minutes));

    Widget toggle(
      String title,
      bool value,
      SeasonSettings Function(SeasonSettings, bool) edit,
    ) => SwitchListTile(
      contentPadding: const EdgeInsetsDirectional.symmetric(horizontal: 16),
      title: Text(title),
      value: value,
      onChanged: (on) async {
        if (on &&
            !await ensureNotificationsAllowed(
              context,
              ref,
              why: l10n.seasonWhy,
            )) {
          return;
        }
        await saveSeasons(ref, (s) => edit(s, on));
      },
    );

    Widget minutes(
      int chosen,
      List<int> choices,
      SeasonSettings Function(SeasonSettings, int) edit,
    ) => NavRow(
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
              toggle(
                l10n.seasonSuhoorSwitch,
                seasons.suhoor,
                (s, on) => s.copyWith(suhoor: on, ramadanAsked: true),
              ),
              if (seasons.suhoor)
                minutes(
                  seasons.suhoorBefore,
                  SeasonSettings.suhoorChoices,
                  (s, n) => s.copyWith(suhoorBefore: n),
                ),
              toggle(
                l10n.seasonIftarSwitch,
                seasons.iftar,
                (s, on) => s.copyWith(iftar: on, ramadanAsked: true),
              ),
              if (seasons.iftar)
                minutes(
                  seasons.iftarBefore,
                  SeasonSettings.iftarChoices,
                  (s, n) => s.copyWith(iftarBefore: n),
                ),
              toggle(
                l10n.seasonFridaySwitch,
                seasons.friday,
                (s, on) => s.copyWith(friday: on, fridayAsked: true),
              ),
              if (seasons.friday)
                minutes(
                  seasons.fridayBefore,
                  SeasonSettings.fridayChoices,
                  (s, n) => s.copyWith(fridayBefore: n),
                ),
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
