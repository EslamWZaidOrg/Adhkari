import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.reminders)),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.screenMargin,
              vertical: AppSpacing.unit,
            ),
            child: Text(l10n.remindersNote),
          ),
          const ReminderEditor(),
          if (ref.watch(settingsProvider.select((s) => s.prayer == null)))
            ListTile(
              leading: const Icon(Icons.location_city),
              title: Text(l10n.chooseCity),
              subtitle: Text(l10n.linkReminders),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(AppRoutes.cities),
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.help_outline),
            title: Text(l10n.remindersTrouble),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(AppRoutes.reminderHelp),
          ),
        ],
      ),
    );
  }
}
