import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/reminders/reminder_kinds.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Few, some or many notifications with one tap. It says "your own" once
/// single switches were changed.
class PresetChooser extends ConsumerWidget {
  const PresetChooser({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final content = ref.watch(contentProvider);
    final chosen = presetOf(settings, content);

    Future<void> choose(ReminderPreset preset) async {
      final why = l10n.permissionWhyNudges;
      final controller = ref.read(settingsProvider.notifier);
      if (!await ensureNotificationsAllowed(context, ref, why: why)) return;
      await controller.change(
        (s) => withPreset(s, preset, content).copyWith(nudgeOfferDone: true),
      );
    }

    Widget chip(String label, bool selected, VoidCallback? onTap) => ChoiceChip(
      label: Text(label),
      selected: selected,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      onSelected: onTap == null ? null : (_) => onTap(),
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(l10n.notifHowMany, style: theme.titleMedium),
          ),
          const SizedBox(height: AppSpacing.unit),
          Wrap(
            spacing: AppSpacing.unit,
            children: [
              for (final preset in ReminderPreset.values)
                chip(
                  switch (preset) {
                    ReminderPreset.few => l10n.notifFew,
                    ReminderPreset.medium => l10n.notifMedium,
                    ReminderPreset.many => l10n.notifMany,
                  },
                  chosen == preset,
                  () => choose(preset),
                ),
            ],
          ),
          // No choice to make: it says that the switches were changed.
          if (chosen == null) ...[
            const SizedBox(height: AppSpacing.unit),
            Text(l10n.notifCustom, style: theme.labelMedium),
          ],
          const SizedBox(height: AppSpacing.unit),
          Text(l10n.notifQuietNote, style: theme.bodySmall),
        ],
      ),
    );
  }
}
