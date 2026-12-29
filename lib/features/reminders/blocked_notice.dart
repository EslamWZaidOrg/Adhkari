import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/reminders/reminder_rules.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// One quiet line on the home screen while reminders are chosen and the phone
/// blocks them. Nothing otherwise.
class BlockedNotice extends ConsumerWidget {
  const BlockedNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final allowed = ref.watch(notificationsAllowedProvider).value;
    if (allowed == null ||
        !shouldShowBlockedNotice(
          settings: ref.watch(settingsProvider),
          content: ref.watch(contentProvider),
          allowed: allowed,
        )) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () async {
                  final service = ref.read(reminderServiceProvider);
                  // Android stops asking after two refusals: then the
                  // settings.
                  if (!await service.requestPermission()) {
                    await service.openSettings();
                  }
                  ref.invalidate(notificationsAllowedProvider);
                },
                icon: const Icon(
                  Icons.notifications_off_outlined,
                  size: AppIconSize.inline,
                ),
                label: Text(l10n.blockedNotice),
              ),
            ),
          ),
          IconButton(
            onPressed: () => ref
                .read(settingsProvider.notifier)
                .change((s) => s.copyWith(blockedNoticeDone: true)),
            tooltip: l10n.blockedNoticeDismiss,
            color: context.colors.textSecondary,
            icon: const Icon(Icons.close, size: AppIconSize.inline),
          ),
        ],
      ),
    );
  }
}
