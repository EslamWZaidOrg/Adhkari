import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Helps when reminders do not arrive: permission, test, battery.
class ReminderHelpScreen extends ConsumerStatefulWidget {
  const ReminderHelpScreen({super.key});

  @override
  ConsumerState<ReminderHelpScreen> createState() => _ReminderHelpScreenState();
}

class _ReminderHelpScreenState extends ConsumerState<ReminderHelpScreen> {
  late final AppLifecycleListener _lifecycle;
  bool? _allowed;

  ReminderService get _service => ref.read(reminderServiceProvider);

  @override
  void initState() {
    super.initState();
    // The user may come back from the system settings.
    _lifecycle = AppLifecycleListener(onResume: _check);
    _check();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final allowed = await _service.isAllowed();
    if (mounted) setState(() => _allowed = allowed);
  }

  void _tell(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final allowed = _allowed;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.remindersTrouble)),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
        children: [
          if (allowed != null)
            Row(
              children: [
                Icon(allowed ? Icons.check_circle_outline : Icons.block),
                const SizedBox(width: AppSpacing.unit),
                Expanded(
                  child: Text(
                    allowed ? l10n.troubleStatusOn : l10n.troubleStatusOff,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          const SizedBox(height: AppSpacing.unit * 2),
          if (allowed ?? false)
            FilledButton(
              onPressed: () async {
                await _service.sendTest(l10n);
                _tell(l10n.testSent);
              },
              child: Text(l10n.sendTest),
            )
          else
            FilledButton(
              onPressed: () async {
                if (!await _service.requestPermission()) {
                  await _service.openSettings();
                }
                await _check();
              },
              child: Text(l10n.allow),
            ),
          const SizedBox(height: AppSpacing.unit * 4),
          Text(l10n.batteryTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.unit),
          Text(l10n.batteryNote),
          const SizedBox(height: AppSpacing.unit * 2),
          OutlinedButton(
            onPressed: () async {
              if (!await ref.read(platformProvider).openBatterySettings()) {
                _tell(l10n.batteryUnavailable);
              }
            },
            child: Text(l10n.batteryOpen),
          ),
          const SizedBox(height: AppSpacing.unit * 4),
          Text(l10n.reopenNote),
        ],
      ),
    );
  }
}
