import 'package:adhkari/features/push/push_providers.dart';
import 'package:adhkari/features/push/push_sync.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Whether news arrive on this phone, in words, with the one button that mends
/// what is wrong.
class NewsStatusRow extends ConsumerWidget {
  const NewsStatusRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(newsStateProvider).value;
    if (state == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);

    Future<void> allow() async {
      final service = ref.read(reminderServiceProvider);
      final container = ProviderScope.containerOf(context, listen: false);
      // Android stops asking after two refusals: then the settings.
      if (!await service.requestPermission()) await service.openSettings();
      container
        ..invalidate(notificationsAllowedProvider)
        ..invalidate(newsStateProvider);
    }

    void again() => ref.read(pushRetryProvider.notifier).ask();

    final (String text, String? action, VoidCallback? fix) = switch (state) {
      NewsState.working => (l10n.newsStatusWorking, null, null),
      NewsState.off => (l10n.newsStatusOff, null, null),
      NewsState.muted => (l10n.newsStatusMuted, null, null),
      NewsState.noPermission => (
        l10n.newsStatusPermission,
        l10n.newsStatusAllow,
        allow,
      ),
      NewsState.channelBlocked => (
        l10n.newsStatusChannel,
        l10n.newsStatusOpen,
        () => ref.read(reminderServiceProvider).openSettings(),
      ),
      NewsState.noServices => (
        l10n.newsStatusNoServices,
        l10n.newsStatusRetry,
        again,
      ),
      NewsState.notRegistered => (
        l10n.newsStatusPending,
        l10n.newsStatusRetry,
        again,
      ),
    };
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 16,
        vertical: 10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.newsStatusTitle,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(text, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ),
          if (action != null) TextButton(onPressed: fix, child: Text(action)),
        ],
      ),
    );
  }
}
