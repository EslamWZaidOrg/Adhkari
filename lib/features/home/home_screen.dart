import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/features/stats/popular_card.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/app_icon_badge.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/always/sounds_card.dart';
import 'package:adhkari/features/home/hero_card.dart';
import 'package:adhkari/features/home/home_summary.dart';
import 'package:adhkari/features/home/week_card.dart';
import 'package:adhkari/features/my_wird/my_wird_controller.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/inbox/inbox_button.dart';
import 'package:adhkari/features/home/next_prayer_card.dart';
import 'package:adhkari/features/home/notice_card.dart';
import 'package:adhkari/features/home/quick_access.dart';
import 'package:adhkari/features/home/today_card.dart';
import 'package:adhkari/features/online_library/library_home_section.dart';
import 'package:adhkari/features/remote/news_refresh.dart';
import 'package:adhkari/features/season/season_card.dart';
import 'package:adhkari/features/share_today/share_today_card.dart';
import 'package:adhkari/features/share_today/shares_card.dart';
import 'package:adhkari/features/suggestions/suggestion_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const _between = SizedBox(height: AppSpacing.gap);
  static const _section = SizedBox(height: AppSpacing.section);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final settings = ref.watch(settingsProvider);
    final content = ref.watch(contentProvider);
    final senior = settings.seniorMode;
    final hour = settings.boundsAt(now).kindAt(now);
    final kind = content.available(hour);
    final wirds = [
      for (final k in WirdKind.values)
        if (content.has(k)) k,
    ];
    final shared = ref.watch(suggestionProvider).value;
    // A wird of the user has its row, so it needs no shortcut besides.
    final hasMyWird = ref.watch(myWirdProvider)?.isNotEmpty ?? false;

    return Scaffold(
      body: PullForNews(
        child: ListView(
          padding: EdgeInsetsDirectional.fromSTEB(
            AppSpacing.screenMargin,
            AppSpacing.unit,
            AppSpacing.screenMargin,
            16 + MediaQuery.paddingOf(context).bottom,
          ),
          // The order is the owner's: what is done today first, then what is
          // read and sent, then the ways elsewhere.
          children: [
            const AppEntrance(child: _Header()),
            _between,
            AppEntrance(index: 1, child: HeroCard(kind)),
            const AppEntrance(index: 1, child: SoundsCard()),
            if (wirds.isNotEmpty) ...[
              _between,
              AppEntrance(
                index: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionHeader(l10n.today),
                    TodayCard(wirds, large: senior),
                  ],
                ),
              ),
            ],
            const AppEntrance(index: 2, child: HomeSummary()),
            _between,
            const AppEntrance(index: 2, child: NextPrayerCard()),
            const AppEntrance(index: 3, child: WeekCard()),
            AppEntrance(index: 3, child: HomeNoticeCard(kind ?? hour)),
            const AppEntrance(index: 3, child: SeasonCard()),
            // Always as many children: a lazy list matches them by place, and
            // the picture arrives a moment after the rest.
            if (shared == null) ...const [
              SizedBox.shrink(),
              SizedBox.shrink(),
            ] else ...[
              _section,
              AppEntrance(index: 4, child: ShareTodayCard(shared)),
            ],
            _between,
            const AppEntrance(index: 4, child: SharesCard()),
            const AppEntrance(index: 4, child: PopularCard()),
            const AppEntrance(index: 5, child: LibraryHomeSection()),
            _section,
            AppEntrance(
              index: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader(l10n.quickAccess),
                  const SizedBox(height: 4),
                  ShortcutGrid([
                    for (final shortcut in homeShortcuts)
                      if ((shortcut.shown?.call(content) ?? true) &&
                          !(hasMyWird && shortcut.icon == AppIcons.myWird))
                        shortcut,
                  ], large: senior),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The mark of the app beside the greeting and its name, the settings and the
/// two dates.
class _Header extends ConsumerWidget {
  const _Header();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final now = ref.watch(nowProvider);
    final settings = ref.watch(settingsProvider);
    final greeting = switch (settings.boundsAt(now).kindAt(now)) {
      WirdKind.morning => l10n.goodMorning,
      WirdKind.evening => l10n.goodEvening,
      _ => l10n.goodNight,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            // Its room goes to the words on a narrow phone with large text.
            if (!hasLargeText(context) ||
                MediaQuery.sizeOf(context).width >= 400) ...[
              const ExcludeSemantics(child: AppIconBadge(size: 40)),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    greeting,
                    style: theme.labelLarge?.copyWith(color: colors.gold),
                  ),
                  Semantics(
                    header: true,
                    child: Text(l10n.appTitle, style: theme.titleLarge),
                  ),
                ],
              ),
            ),
            const InboxButton(),
            const SizedBox(width: 4),
            IconButton.filledTonal(
              onPressed: () => context.push(AppRoutes.settings),
              tooltip: l10n.settings,
              icon: const Icon(AppIcons.settings),
            ),
          ],
        ),
        const SizedBox(height: 4),
        // Below the button, so that the line has the whole width.
        Text(
          [
            l10n.hijriDate(now, settings, ref.watch(hijriShiftProvider)),
            l10n.date(now, settings, format: 'EEEE d MMMM'),
          ].join(hasLargeText(context) ? '\n' : '  ·  '),
          style: theme.bodySmall,
        ),
      ],
    );
  }
}
