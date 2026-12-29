import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/suggestions/suggestion_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _save(WidgetRef ref, NudgeSettings Function(NudgeSettings) edit) =>
    ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(nudges: edit(s.nudges)));

/// A switch that asks for the permission before it turns on.
Widget _switch(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  required bool value,
  required String subtitle,
  required NudgeSettings Function(NudgeSettings, bool) edit,
}) => SwitchListTile(
  contentPadding: const EdgeInsetsDirectional.symmetric(
    horizontal: 16,
    vertical: 6,
  ),
  title: Text(title, style: Theme.of(context).textTheme.titleMedium),
  subtitle: Text(subtitle),
  value: value,
  onChanged: (on) async {
    final why = AppLocalizations.of(context).permissionWhyNudges;
    if (on && !await ensureNotificationsAllowed(context, ref, why: why)) {
      return;
    }
    await _save(ref, (n) => edit(n, on));
    if (on) {
      // Answers the offer of the home screen.
      await ref
          .read(settingsProvider.notifier)
          .change((s) => s.copyWith(nudgeOfferDone: true));
    }
  },
);

/// The dhikr notifications of the day: off until the user turns them on.
class NudgeEditor extends ConsumerWidget {
  const NudgeEditor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final nudges = settings.nudges;
    final theme = Theme.of(context).textTheme;

    Widget time(
      IconData icon,
      String title,
      int minute,
      NudgeSettings Function(int) edit,
    ) => NavRow(
      icon: icon,
      title: title,
      subtitle: l10n.clockTime(minute, settings),
      onTap: () async {
        final messenger = ScaffoldMessenger.of(context);
        final picked = await pickMinute(context, minute);
        if (picked == null) return;
        final next = edit(picked);
        if (next.from >= next.to) {
          messenger.showSnackBar(
            SnackBar(content: Text(l10n.nudgesWindowInvalid)),
          );
          return;
        }
        await _save(ref, (_) => next);
      },
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListGroup(
          children: [
            _switch(
              context,
              ref,
              title: l10n.nudgesSwitch,
              subtitle: nudges.enabled
                  ? l10n.nudgesSummary(settings.number(nudges.perDay))
                  : l10n.nudgesOff,
              value: nudges.enabled,
              edit: (n, on) => n.copyWith(enabled: on),
            ),
            if (nudges.enabled) ...[
              Padding(
                padding: const EdgeInsetsDirectional.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l10n.nudgesPerDay, style: theme.bodyLarge),
                    const SizedBox(height: AppSpacing.unit),
                    Wrap(
                      spacing: AppSpacing.unit,
                      children: [
                        for (final n in NudgeSettings.perDayChoices)
                          ChoiceChip(
                            label: Text(settings.number(n)),
                            selected: n == nudges.perDay,
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            onSelected: (_) =>
                                _save(ref, (x) => x.copyWith(perDay: n)),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              time(
                AppIcons.clock,
                l10n.nudgesFrom,
                nudges.from,
                (m) => nudges.copyWith(from: m),
              ),
              time(
                AppIcons.sleep,
                l10n.nudgesTo,
                nudges.to,
                (m) => nudges.copyWith(to: m),
              ),
            ],
          ],
        ),
        if (nudges.enabled) ...[
          const SizedBox(height: AppSpacing.unit * 2),
          Text(l10n.nudgesTypes, style: theme.titleSmall),
          const SizedBox(height: AppSpacing.unit),
          ListGroup(
            children: [
              for (final type in SuggestionType.values)
                CheckboxListTile(
                  contentPadding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 16,
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(l10n.suggestionTypeName(type)),
                  value: nudges.types.contains(type),
                  // At least one stays chosen.
                  onChanged:
                      nudges.types.length == 1 && nudges.types.contains(type)
                      ? null
                      : (on) => _save(
                          ref,
                          (n) => n.copyWith(
                            types: on!
                                ? {...n.types, type}
                                : n.types.difference({type}),
                          ),
                        ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.unit),
          Text(l10n.nudgesStop, style: theme.bodySmall),
        ],
      ],
    );
  }
}

class FridayEditor extends ConsumerWidget {
  const FridayEditor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final nudges = settings.nudges;
    return ListGroup(
      children: [
        _switch(
          context,
          ref,
          title: l10n.fridayTitle,
          subtitle: l10n.fridayNote,
          value: nudges.friday,
          edit: (n, on) => n.copyWith(friday: on),
        ),
        if (nudges.friday)
          NavRow(
            icon: AppIcons.clock,
            title: l10n.fridayTime,
            subtitle: l10n.clockTime(nudges.fridayMinute, settings),
            onTap: () async {
              final minute = await pickMinute(context, nudges.fridayMinute);
              if (minute != null) {
                await _save(ref, (n) => n.copyWith(fridayMinute: minute));
              }
            },
          ),
      ],
    );
  }
}
