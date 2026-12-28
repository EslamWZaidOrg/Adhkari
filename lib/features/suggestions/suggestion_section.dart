import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_actions.dart';
import 'package:adhkari/features/suggestions/suggestion_controller.dart';
import 'package:adhkari/features/suggestions/suggestion_labels.dart';
import 'package:adhkari/features/suggestions/suggestion_text.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The current suggestion on the home screen, with the offer to receive one
/// every day.
class SuggestionSection extends ConsumerWidget {
  const SuggestionSection(this.dhikr, {super.key});

  final Dhikr dhikr;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final offer = ref.watch(
      settingsProvider.select((s) => !s.nudgeOfferDone && !s.nudges.enabled),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.kindName(dhikr)),
        const SizedBox(height: 8),
        AppCard(
          padding: EdgeInsetsDirectional.zero,
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  container: true,
                  button: true,
                  child: InkWell(
                    onTap: () => context.push(AppRoutes.dhikr(dhikr.id)),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.all(20),
                      child: SuggestionText(dhikr, virtueLines: 2),
                    ),
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ShareButton(dhikr),
                      TextButton.icon(
                        onPressed: () =>
                            ref.read(suggestionProvider.notifier).next(),
                        icon: const Icon(
                          Icons.autorenew,
                          size: AppIconSize.inline,
                        ),
                        label: Text(l10n.anotherOne),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (offer) const _Offer(),
      ],
    );
  }
}

/// One quiet line that leads to the notifications, until it is answered.
class _Offer extends ConsumerWidget {
  const _Offer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    void done() => ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(nudgeOfferDone: true));
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit),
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
                icon: const Icon(
                  Icons.notifications_none,
                  size: AppIconSize.inline,
                ),
                label: Text(l10n.offerNudges),
              ),
            ),
          ),
          IconButton(
            onPressed: done,
            tooltip: l10n.offerDismiss,
            color: context.colors.textSecondary,
            icon: const Icon(Icons.close, size: AppIconSize.inline),
          ),
        ],
      ),
    );
  }
}
