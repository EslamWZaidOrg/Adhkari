import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One quiet line at the end of the home screen that leads to the daily
/// notifications, until it is answered.
class NudgeOffer extends ConsumerWidget {
  const NudgeOffer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final offer = ref.watch(
      settingsProvider.select((s) => !s.nudgeOfferDone && !s.nudges.enabled),
    );
    if (!offer) return const SizedBox.shrink();
    void done() => ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(nudgeOfferDone: true));
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit * 2),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () {
                  done();
                  context.push(AppRoutes.reminders);
                },
                icon: const Icon(AppIcons.bell, size: AppIconSize.inline),
                label: Text(l10n.offerNudges),
              ),
            ),
          ),
          IconButton(
            onPressed: done,
            tooltip: l10n.offerDismiss,
            color: context.colors.textSecondary,
            icon: const Icon(AppIcons.close, size: AppIconSize.inline),
          ),
        ],
      ),
    );
  }
}
