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
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/features/khatma/khatma_card.dart';
import 'package:adhkari/features/quran/quran_home_card.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/hero_card.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/home/next_prayer_card.dart';
import 'package:adhkari/features/home/notice_card.dart';
import 'package:adhkari/features/home/quick_access.dart';
import 'package:adhkari/features/home/today_card.dart';
import 'package:adhkari/features/online_library/library_home_section.dart';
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

  static const _between = SizedBox(height: 16);
  static const _section = SizedBox(height: 24);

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
    // The card of the Quran takes the place of its shortcut.
    final readQuran =
        ref.watch(quranPlaceProvider).value != null || homeKhatma(ref) != null;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsetsDirectional.fromSTEB(
            AppSpacing.screenMargin,
            12,
            AppSpacing.screenMargin,
            16 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            const AppEntrance(child: _Header()),
            _between,
            AppEntrance(index: 1, child: HeroCard(kind)),
            AppEntrance(index: 2, child: HomeNoticeCard(kind ?? hour)),
            const AppEntrance(index: 2, child: SeasonCard()),
            _between,
            const AppEntrance(index: 2, child: NextPrayerCard()),
            const AppEntrance(index: 2, child: QuranHomeCard()),
            // Always as many children: a lazy list matches them by place, and
            // the picture arrives a moment after the rest.
            if (shared == null) ...const [
              SizedBox.shrink(),
              SizedBox.shrink(),
            ] else ...[
              _between,
              AppEntrance(index: 3, child: ShareTodayCard(shared)),
            ],
            _between,
            AppEntrance(index: 4, child: SharesCard(shared)),
            const AppEntrance(index: 4, child: PopularCard()),
            const AppEntrance(index: 4, child: LibraryHomeSection()),
            if (wirds.isNotEmpty) ...[
              _section,
              AppEntrance(
                index: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionHeader(l10n.today),
                    const SizedBox(height: 4),
                    TodayCard(wirds, large: senior),
                  ],
                ),
              ),
            ],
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
                          !(readQuran && shortcut.open == openQuran))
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
                MediaQuery.sizeOf(context).width >= 360) ...[
              const ExcludeSemantics(child: AppIconBadge(size: 48)),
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
                    child: Text(l10n.appTitle, style: theme.headlineSmall),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => context.push(AppRoutes.settings),
              tooltip: l10n.settings,
              icon: const Icon(AppIcons.settings),
            ),
          ],
        ),
        const SizedBox(height: 8),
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
