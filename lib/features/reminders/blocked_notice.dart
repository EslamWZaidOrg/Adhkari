import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/on_time.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/reminders/reminder_rules.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// One quiet line on the home screen while reminders are chosen and the phone
/// blocks them, or could deliver the prayer alerts late. Nothing otherwise.
class BlockedNotice extends ConsumerWidget {
  const BlockedNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final allowed = ref.watch(notificationsAllowedProvider).value;
    final exact = ref.watch(exactAlarmsAllowedProvider).value;
    final change = ref.read(settingsProvider.notifier).change;
    if (allowed == null) return const SizedBox.shrink();
    if (shouldShowBlockedNotice(
      settings: settings,
      content: ref.watch(contentProvider),
      allowed: allowed,
    )) {
      return _Line(
        icon: AppIcons.bellOff,
        text: l10n.blockedNotice,
        onTap: () async {
          final service = ref.read(reminderServiceProvider);
          // Android stops asking after two refusals: then the settings.
          if (!await service.requestPermission()) {
            await service.openSettings();
          }
          ref.invalidate(notificationsAllowedProvider);
        },
        onDismiss: () => change((s) => s.copyWith(blockedNoticeDone: true)),
      );
    }
    if (exact != null &&
        shouldShowOnTimeNotice(
          settings: settings,
          allowed: allowed,
          exact: exact,
        )) {
      return _Line(
        icon: AppIcons.clock,
        text: l10n.onTimeNotice,
        onTap: () => allowExactAlarms(ref),
        onDismiss: () => change((s) => s.copyWith(onTimeNoticeDone: true)),
      );
    }
    return const SizedBox.shrink();
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.icon,
    required this.text,
    required this.onTap,
    required this.onDismiss,
  });

  final IconData icon;
  final String text;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit),
    child: Row(
      children: [
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: onTap,
              icon: Icon(icon, size: AppIconSize.inline),
              label: Text(text),
            ),
          ),
        ),
        IconButton(
          onPressed: onDismiss,
          tooltip: AppLocalizations.of(context).blockedNoticeDismiss,
          color: context.colors.textSecondary,
          icon: const Icon(AppIcons.close, size: AppIconSize.inline),
        ),
      ],
    ),
  );
}
