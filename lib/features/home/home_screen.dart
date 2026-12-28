import 'package:adhkari/app/horizon_arc.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/wird_planner.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/dhikr/documentation_sheet.dart';
import 'package:adhkari/features/home/dhikr_of_day.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/home/next_prayer_card.dart';
import 'package:adhkari/features/home/quick_access.dart';
import 'package:adhkari/features/home/time_sheet.dart';
import 'package:adhkari/features/home/today_card.dart';
import 'package:adhkari/features/progress/progress_screen.dart';
import 'package:adhkari/features/session/session_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const _between = SizedBox(height: 16);
  static const _section = SizedBox(height: 32);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final settings = ref.watch(settingsProvider);
    final content = ref.watch(contentProvider);
    final senior = settings.seniorMode;
    final kind = content.available(settings.boundsAt(now).kindAt(now));
    final rings = senior
        ? const <WirdKind>[]
        : [
            for (final k in WirdKind.timed)
              if (content.has(k)) k,
          ];
    final daily = senior ? null : dhikrOfDay(content, ref.watch(todayProvider));

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.screenMargin,
            12,
            AppSpacing.screenMargin,
            32,
          ),
          children: [
            const AppEntrance(child: _Header()),
            _between,
            AppEntrance(index: 1, child: _Hero(kind)),
            _between,
            const AppEntrance(index: 2, child: NextPrayerCard()),
            _section,
            AppEntrance(
              index: 3,
              child: _QuickAccess(current: kind, withCalendar: rings.isEmpty),
            ),
            if (rings.isNotEmpty) ...[
              _section,
              AppEntrance(
                index: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionHeader(
                      l10n.today,
                      trailing: TextButton(
                        onPressed: () => context.push(AppRoutes.progress),
                        child: Text(l10n.yourDays),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TodayCard(rings),
                  ],
                ),
              ),
            ],
            if (daily != null) ...[
              _section,
              AppEntrance(index: 5, child: _DailyDhikr(daily)),
            ],
          ],
        ),
      ),
    );
  }
}

/// The greeting, the name of the app and the two dates.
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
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
                    child: Text(l10n.appTitle, style: theme.headlineMedium),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => context.push(AppRoutes.settings),
              tooltip: l10n.settings,
              icon: const Icon(Icons.settings_outlined),
            ),
          ],
        ),
        // Below the button, so that the line has the whole width.
        Text(
          [
            l10n.hijriDate(now, settings),
            l10n.date(now, settings, format: 'EEEE d MMMM'),
          ].join(hasLargeText(context) ? '\n' : '  ·  '),
          style: theme.bodySmall,
        ),
      ],
    );
  }
}

/// The arc of the day and the wird of this hour with its one button.
class _Hero extends ConsumerWidget {
  const _Hero(this.kind);

  /// Null when there is no content at all.
  final WirdKind? kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final bounds = ref.watch(settingsProvider).boundsAt(now);
    final kind = this.kind;
    return AppCard(
      variant: AppCardVariant.hero,
      padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HorizonArc(progress: bounds.arcProgressAt(now), height: 104),
          if (kind == null)
            Text(l10n.noContent, textAlign: TextAlign.center)
          else
            _CurrentWird(kind),
        ],
      ),
    );
  }
}

class _CurrentWird extends ConsumerWidget {
  const _CurrentWird(this.kind);

  final WirdKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final number = ref.watch(settingsProvider).number;
    final wird = l10n.wirdName(kind);
    final progress = ref.watch(wirdProgressProvider(kind));
    final total = progress?.total ?? ref.watch(contentProvider).of(kind).length;
    final done = progress?.done ?? 0;
    final completed =
        (progress?.completed ?? false) && (done == 0 || done == total);
    final started = (progress?.started ?? false) && !completed;
    final canLimit = canLimitTime(ref.watch(contentProvider).of(kind));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ref.watch(isReturningProvider)) ...[
          Text(
            l10n.welcomeBack,
            textAlign: TextAlign.center,
            style: theme.bodyLarge,
          ),
          const SizedBox(height: 12),
        ],
        if (completed) ...[
          Icon(Icons.check_circle_outline, color: colors.gold),
          const SizedBox(height: 4),
        ],
        Semantics(
          header: true,
          child: Text(
            completed ? l10n.wirdDone(wird) : wird,
            textAlign: TextAlign.center,
            style: theme.headlineMedium,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          started
              ? l10n.wirdProgress(number(done), number(total))
              : l10n.wirdSize(number(total)),
          textAlign: TextAlign.center,
          style: theme.bodyLarge?.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: 16),
        if (completed)
          OutlinedButton(
            onPressed: () => _open(context),
            child: Text(l10n.start),
          )
        else
          FilledButton(
            onPressed: () => _open(context),
            child: Text(started ? l10n.resume : l10n.start),
          ),
        if (canLimit && !completed) ...[
          const SizedBox(height: 4),
          TextButton.icon(
            onPressed: () => showTimeSheet(context, kind),
            icon: const Icon(Icons.schedule, size: AppIconSize.inline),
            label: Text(l10n.timeQuestion),
          ),
        ],
      ],
    );
  }

  void _open(BuildContext context) => context.push(AppRoutes.session(kind));
}

class _QuickAccess extends ConsumerWidget {
  const _QuickAccess({required this.current, required this.withCalendar});

  final WirdKind? current;

  /// The calendar gets a card of its own when there are no rings to open it.
  final bool withCalendar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final content = ref.watch(contentProvider);
    final showMissing = ref.watch(showsUnreviewedProvider);
    final senior = ref.watch(settingsProvider.select((s) => s.seniorMode));
    final shortcuts = [
      for (final kind in WirdKind.values)
        if (kind != current)
          if (content.has(kind))
            Shortcut(
              icon: AppIcons.wird(kind),
              label: l10n.wirdName(kind),
              onTap: () => context.push(AppRoutes.session(kind)),
            )
          else if (showMissing)
            Shortcut(
              icon: AppIcons.wird(kind),
              label: l10n.wirdName(kind),
              note: l10n.comingSoon,
            ),
      Shortcut(
        icon: Icons.radio_button_unchecked,
        label: l10n.tabTasbih,
        onTap: () => context.go(AppRoutes.tasbih),
      ),
      if (Chapter.values.any((c) => content.inChapter(c).isNotEmpty))
        Shortcut(
          icon: Icons.library_books_outlined,
          label: l10n.chapters,
          onTap: () => context.go(AppRoutes.library),
        ),
      if (withCalendar)
        Shortcut(
          icon: Icons.calendar_month_outlined,
          label: l10n.yourDays,
          onTap: () => context.push(AppRoutes.progress),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.quickAccess),
        const SizedBox(height: 8),
        ShortcutGrid(shortcuts, large: senior),
      ],
    );
  }
}

/// One short dhikr from the content, on a plain surface.
class _DailyDhikr extends ConsumerWidget {
  const _DailyDhikr(this.dhikr);

  final Dhikr dhikr;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final fontSize = ref.watch(settingsProvider).readingFontSize;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.dhikrOfDay),
        const SizedBox(height: 8),
        AppCard(
          onTap: () => context.push(AppRoutes.dhikr(dhikr.id)),
          padding: const EdgeInsetsDirectional.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DhikrText(dhikr, fontSize: fontSize),
              // A missing translation is not worth a line here.
              if (dhikr.english != null) DhikrTranslation(dhikr),
              if (!dhikr.reviewed) ...const [
                SizedBox(height: 12),
                Center(child: UnreviewedBadge()),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
