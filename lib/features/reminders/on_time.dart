import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/sync.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Whether Android lets the app notify at the exact minute.
final exactAlarmsAllowedProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(reminderServiceProvider).isExactAllowed(),
);

/// Opens the system page of the permission, then plans everything again.
Future<void> allowExactAlarms(WidgetRef ref) async {
  // The widget that asked may be gone once the user is back.
  final container = ProviderScope.containerOf(ref.context, listen: false);
  await ref.read(reminderServiceProvider).requestExact();
  container.invalidate(exactAlarmsAllowedProvider);
  await container.read(syncProvider)();
}

/// Says that the prayer alerts can be late, and offers the way to fix it.
/// Nothing when they are off or already exact.
class OnTimeCard extends ConsumerWidget {
  const OnTimeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final exact = ref.watch(exactAlarmsAllowedProvider).value;
    if (exact ?? true) return const SizedBox.shrink();
    if (!settings.prayerAlerts.enabled || settings.prayer == null) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit * 2),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  AppIcons.clock,
                  color: context.colors.gold,
                  size: AppIconSize.inline,
                ),
                const SizedBox(width: AppSpacing.unit),
                Expanded(
                  child: Text(
                    l10n.onTimeTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.unit),
            Text(l10n.onTimeBody),
            const SizedBox(height: AppSpacing.unit * 1.5),
            OutlinedButton(
              onPressed: () => allowExactAlarms(ref),
              child: Text(l10n.onTimeAllow, textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }
}
