import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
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
    final noCity = ref.watch(settingsProvider.select((s) => s.prayer == null));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.reminders)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screenMargin,
          AppSpacing.unit,
          AppSpacing.screenMargin,
          AppSpacing.unit * 4,
        ),
        children: [
          Text(
            l10n.remindersNote,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: context.colors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.unit * 2),
          const AppEntrance(child: ReminderEditor()),
          const SizedBox(height: AppSpacing.unit * 4),
          AppEntrance(
            index: 1,
            child: ListGroup(
              children: [
                if (noCity)
                  NavRow(
                    icon: Icons.location_city_outlined,
                    title: l10n.chooseCity,
                    subtitle: l10n.linkReminders,
                    onTap: () => context.push(AppRoutes.cities),
                  ),
                NavRow(
                  icon: Icons.help_outline,
                  title: l10n.remindersTrouble,
                  onTap: () => context.push(AppRoutes.reminderHelp),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
