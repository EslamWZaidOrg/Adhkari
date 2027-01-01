import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/app_info.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/season.dart';
import 'package:adhkari/core/host.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/sync.dart';
import 'package:adhkari/features/home/home_notice.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/home/today_card.dart';
import 'package:adhkari/features/memorize/memorize_screen.dart';
import 'package:adhkari/features/my_wird/my_wird_controller.dart';
import 'package:adhkari/features/push/push_providers.dart';
import 'package:adhkari/features/reminders/link_opener.dart';
import 'package:adhkari/features/reminders/on_time.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/reminders/reminder_rules.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/features/session/session_controller.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/features/suggestions/suggestion_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// What the app says to the user today: one small card, one action and a
/// button that closes it. Nothing when there is nothing to say.
class HomeNoticeCard extends ConsumerWidget {
  const HomeNoticeCard(this.hour, {super.key});

  /// The wird of this hour.
  final WirdKind hour;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final content = ref.watch(contentProvider);
    final day = ref.watch(todayProvider);
    final allowed = ref.watch(notificationsAllowedProvider).value;
    final exact = ref.watch(exactAlarmsAllowedProvider).value;
    final myWird = ref.watch(myWirdProvider);
    final counts = ref.watch(myWirdCountsProvider);
    final cards = ref.watch(memoCardsProvider).value;
    final dhikr = ref.watch(suggestionProvider).value;
    final finished = isWirdFinished(ref.watch(wirdProgressProvider(hour)));
    // Until everything is known, so that one notice does not replace another
    // under the finger.
    if (allowed == null || myWird == null || cards == null) {
      return const SizedBox.shrink();
    }
    final due = [
      for (final c in cards)
        if (c.dueDay.compareTo(day) <= 0 && content.byId(c.dhikrId) != null)
          c.dhikrId,
    ];
    final remote = ref.watch(remoteAppProvider);
    final now = ref.watch(nowProvider);
    final platform = isIOS ? 'ios' : 'android';
    final message = cardMessage(
      remote.app,
      platform: platform,
      version: appVersion,
      now: now,
      handled: remote.handled,
    );
    final newer = newerVersion(
      remote.app,
      platform: platform,
      version: appVersion,
      now: now,
      handled: remote.handled,
    );
    final notice = homeNotice(
      HomeFacts(
        hasMessage: message != null,
        hasUpdate: newer != null && ref.watch(appLinkProvider) != null,
        askPush:
            ref.watch(pushGatewayProvider) != null &&
            !settings.instantNewsAsked &&
            !settings.muted &&
            ref.watch(notificationsAllowedProvider).value == true,
        day: day,
        hour: hour,
        blocked: shouldShowBlockedNotice(
          settings: settings,
          content: content,
          allowed: allowed,
        ),
        late:
            exact != null &&
            shouldShowOnTimeNotice(
              settings: settings,
              allowed: allowed,
              exact: exact,
            ),
        offerDailyDhikr: !settings.nudgeOfferDone && !settings.nudges.enabled,
        remindersOff: !settings.muted && !anyReminderOn(settings, content),
        noCity: settings.prayer == null,
        slot: ref.watch(shareMomentProvider).slot,
        fridayCard:
            settings.seasons.enabled &&
            seasonAt(
                  ref.watch(nowProvider),
                  prayer: settings.prayer,
                  shift: ref.watch(hijriShiftProvider),
                ).card ==
                SeasonCardKind.friday,
        canShare: dhikr != null,
        sharedToday: settings.shareStats.on(day),
        sharedInAll: settings.shareStats.total,
        wirdFinished: finished,
        myWirdSize: myWird.length,
        myWirdDone: myWirdDone(myWird, counts),
        reviewsDue: due.length,
        senior: settings.seniorMode,
        dismissedDay: settings.noticeDay,
      ),
    );
    if (notice == null) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final change = ref.read(settingsProvider.notifier).change;
    void push(String route) => context.push(route);
    void send() => showShareSheet(context, dhikr!);

    final language = Localizations.localeOf(context).languageCode;
    void follow(RemoteAction action) =>
        ref.read(linkOpenerProvider).openAction(action);

    final (
      IconData icon,
      String text,
      String? action,
      VoidCallback? act,
    ) = switch (notice) {
      HomeNotice.message => (
        AppIcons.bell,
        message!.body(language),
        switch (message.action) {
          null => null,
          OpenStore() => l10n.remoteUpdateAction,
          OpenItem() => l10n.remoteActionItem,
          OpenScreen() => l10n.remoteActionScreen,
        },
        switch (message.action) {
          null => null,
          final offered => () {
            follow(offered);
            ref.read(remoteAppProvider.notifier).handle(message.id);
          },
        },
      ),
      HomeNotice.askPush => (
        AppIcons.bell,
        l10n.remotePushAsk,
        l10n.remotePushYes,
        () => change((s) => s.copyWith(instantNews: true)),
      ),
      HomeNotice.update => (
        AppIcons.sparkle,
        l10n.remoteUpdateNotice,
        l10n.remoteUpdateAction,
        () => follow(const OpenStore()),
      ),
      HomeNotice.blocked => (
        AppIcons.bellOff,
        l10n.blockedNotice,
        l10n.homeNoticeBlockedAction,
        () async {
          final service = ref.read(reminderServiceProvider);
          final container = ProviderScope.containerOf(context, listen: false);
          // Android stops asking after two refusals: then the settings.
          if (!await service.requestPermission()) {
            await service.openSettings();
          }
          container.invalidate(notificationsAllowedProvider);
          await container.read(syncProvider)();
        },
      ),
      HomeNotice.late => (
        AppIcons.clock,
        l10n.onTimeNotice,
        l10n.homeNoticeLateAction,
        () => allowExactAlarms(ref),
      ),
      HomeNotice.thursdayPicture || HomeNotice.fridayPicture => (
        AppIcons.image,
        notice == HomeNotice.thursdayPicture
            ? l10n.homeNoticeThursday
            : l10n.homeNoticeFriday,
        l10n.homeNoticePictureAction,
        send,
      ),
      HomeNotice.reviews => (
        AppIcons.memorize,
        l10n.homeNoticeReviews,
        l10n.homeNoticeReviewsAction,
        () => push(AppRoutes.memorizeDhikr(due.first)),
      ),
      HomeNotice.myWirdUnfinished => (
        AppIcons.myWird,
        l10n.homeNoticeMyWird,
        l10n.homeNoticeMyWirdAction,
        () => push(AppRoutes.myWird),
      ),
      HomeNotice.myWirdEmpty => (
        AppIcons.myWird,
        l10n.homeNoticeMyWirdEmpty,
        l10n.homeNoticeMyWirdEmptyAction,
        () => push(AppRoutes.myWird),
      ),
      HomeNotice.offerDailyDhikr => (
        AppIcons.bell,
        l10n.offerNudges,
        l10n.homeNoticeRemindAction,
        () {
          change((s) => s.copyWith(nudgeOfferDone: true));
          push(AppRoutes.reminders);
        },
      ),
      HomeNotice.remindersOff => (
        AppIcons.bell,
        l10n.homeNoticeRemindersOff,
        l10n.homeNoticeRemindAction,
        () => push(AppRoutes.reminders),
      ),
      HomeNotice.noCity => (
        AppIcons.city,
        l10n.homeNoticeNoCity,
        l10n.homeNoticeNoCityAction,
        () => push(AppRoutes.cities),
      ),
      HomeNotice.firstShare => (
        AppIcons.send,
        l10n.homeNoticeFirstShare,
        l10n.homeNoticeShareAction,
        send,
      ),
      HomeNotice.share => (
        AppIcons.send,
        l10n.homeNoticeShare,
        l10n.homeNoticeShareAction,
        send,
      ),
      HomeNotice.shareAfterWird => (
        AppIcons.send,
        l10n.homeNoticeAfterWird,
        l10n.homeNoticeShareAction,
        send,
      ),
    };

    final shownMessage = notice == HomeNotice.message ? message : null;
    void dismiss() {
      // Closing the question is "no": it is not asked again.
      if (notice == HomeNotice.askPush) {
        change((s) => s.copyWith(instantNews: false));
        return;
      }
      final remoteId = switch (notice) {
        HomeNotice.message => message!.id,
        HomeNotice.update => updateHandledId(newer!),
        _ => null,
      };
      if (remoteId != null) {
        ref.read(remoteAppProvider.notifier).handle(remoteId);
      }
      change(
        (s) => s.copyWith(
          noticeDay: day,
          blockedNoticeDone: notice == HomeNotice.blocked ? true : null,
          onTimeNoticeDone: notice == HomeNotice.late ? true : null,
          nudgeOfferDone: notice == HomeNotice.offerDailyDhikr ? true : null,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit * 2),
      child: _Notice(
        key: ValueKey('notice-${notice.name}'),
        icon: icon,
        title: shownMessage?.title(language),
        source: shownMessage?.source ?? '',
        refuse: notice == HomeNotice.askPush ? l10n.remotePushNo : null,
        // The words of a message may be in the other language of the app.
        direction: shownMessage == null
            ? null
            : shownMessage.english(language)
            ? TextDirection.ltr
            : TextDirection.rtl,
        warning: notice.isWarning,
        text: text,
        action: action,
        onTap: act,
        dismissLabel: notice == HomeNotice.offerDailyDhikr
            ? l10n.offerDismiss
            : l10n.blockedNoticeDismiss,
        onDismiss: dismiss,
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.warning,
    required this.text,
    required this.action,
    required this.onTap,
    required this.dismissLabel,
    required this.onDismiss,
    this.title,
    this.source = '',
    this.direction,
    this.refuse,
    super.key,
  });

  final IconData icon;
  final bool warning;
  final String text;
  final String? action;
  final VoidCallback? onTap;

  /// Of a message of the owner: its title, the source of religious words, and
  /// the direction of its words.
  final String? title;
  final String source;
  final TextDirection? direction;

  /// The other answer of a question: then both are buttons.
  final String? refuse;
  final String dismissLabel;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    return AppCard(
      // A warning is told apart by its icon and words, and by its edge.
      variant: warning ? AppCardVariant.outlined : AppCardVariant.plain,
      padding: EdgeInsetsDirectional.zero,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Semantics(
              container: true,
              button: onTap != null && refuse == null,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.large),
                onTap: refuse == null ? onTap : null,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 4, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!hasLargeText(context)) ...[
                        ExcludeSemantics(child: IconTile(icon, size: 40)),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (title != null)
                              Text(
                                title!,
                                textDirection: direction,
                                style: theme.titleSmall,
                              ),
                            Text(
                              text,
                              textDirection: direction,
                              style: theme.bodyMedium,
                            ),
                            if (source.isNotEmpty)
                              Text(
                                source,
                                textDirection: direction,
                                style: theme.bodySmall,
                              ),
                            if (refuse != null)
                              Wrap(
                                children: [
                                  TextButton(
                                    onPressed: onTap,
                                    child: Text(action!),
                                  ),
                                  TextButton(
                                    onPressed: onDismiss,
                                    child: Text(refuse!),
                                  ),
                                ],
                              )
                            else if (action != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                action!,
                                style: theme.labelLarge?.copyWith(
                                  color: colors.gold,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(top: 4, end: 4),
            child: IconButton(
              onPressed: onDismiss,
              tooltip: dismissLabel,
              color: colors.textSecondary,
              icon: const Icon(AppIcons.close, size: AppIconSize.inline),
            ),
          ),
        ],
      ),
    );
  }
}
