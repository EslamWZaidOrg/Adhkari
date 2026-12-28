import 'package:adhkari/app/horizon_arc.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/wird_planner.dart';
import 'package:adhkari/features/home/time_sheet.dart';
import 'package:adhkari/features/progress/progress_screen.dart';
import 'package:adhkari/features/session/session_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final settings = ref.watch(settingsProvider);
    final content = ref.watch(contentProvider);
    final bounds = settings.boundsAt(now);
    final kind = content.available(bounds.kindAt(now));
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actionsPadding: const EdgeInsetsDirectional.only(end: AppSpacing.unit),
        actions: [
          IconButton(
            onPressed: () => context.push(AppRoutes.settings),
            tooltip: l10n.settings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSpacing.screenMargin,
          vertical: AppSpacing.unit * 2,
        ),
        children: [
          HorizonArc(progress: bounds.arcProgressAt(now)),
          const SizedBox(height: AppSpacing.unit),
          if (kind == null)
            Text(l10n.noContent, textAlign: TextAlign.center)
          else
            _CurrentWird(kind),
          const SizedBox(height: AppSpacing.unit * 4),
          _QuickAccess(current: kind),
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
    final theme = Theme.of(context);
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
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: AppSpacing.unit * 2),
        ],
        Semantics(
          header: true,
          child: Text(
            completed ? l10n.wirdDone(wird) : wird,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.unit / 2),
        Text(
          started
              ? l10n.wirdProgress(number(done), number(total))
              : l10n.wirdSize(number(total)),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.unit * 3),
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
          const SizedBox(height: AppSpacing.unit),
          TextButton.icon(
            onPressed: () => showTimeSheet(context, kind),
            icon: const Icon(Icons.schedule),
            label: Text(l10n.timeQuestion),
          ),
        ],
      ],
    );
  }

  void _open(BuildContext context) => context.push(AppRoutes.session(kind));
}

class _QuickAccess extends ConsumerWidget {
  const _QuickAccess({required this.current});

  final WirdKind? current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final content = ref.watch(contentProvider);
    final showMissing = ref.watch(showsUnreviewedProvider);
    final settings = ref.watch(settingsProvider);
    final next = settings.prayer?.nextAfter(ref.watch(nowProvider));
    const icons = {
      WirdKind.morning: Icons.wb_twilight,
      WirdKind.evening: Icons.nights_stay_outlined,
      WirdKind.sleep: Icons.bedtime_outlined,
      WirdKind.waking: Icons.alarm_outlined,
      WirdKind.afterPrayer: Icons.done_all,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.quickAccess,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        for (final kind in WirdKind.values)
          if (kind != current)
            if (content.has(kind))
              _Entry(
                icon: icons[kind]!,
                label: l10n.wirdName(kind),
                onTap: () => context.push(AppRoutes.session(kind)),
              )
            else if (showMissing)
              _Entry(
                icon: icons[kind]!,
                label: l10n.wirdName(kind),
                note: l10n.comingSoon,
              ),
        _Entry(
          icon: Icons.radio_button_checked,
          label: l10n.tabTasbih,
          onTap: () => context.go(AppRoutes.tasbih),
        ),
        _Entry(
          icon: Icons.schedule,
          label: l10n.prayerTimes,
          note: next == null
              ? null
              : l10n.nextPrayer(
                  l10n.prayerName(next.$1),
                  l10n.timeOf(next.$2, settings),
                ),
          onTap: () => context.push(AppRoutes.prayerTimes),
        ),
        _Entry(
          icon: Icons.calendar_month_outlined,
          label: l10n.yourDays,
          onTap: () => context.push(AppRoutes.progress),
        ),
      ],
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({
    required this.icon,
    required this.label,
    this.note,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String? note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      enabled: onTap != null,
      onTap: onTap,
      leading: Icon(icon),
      title: Text(label),
      subtitle: note == null ? null : Text(note!),
      trailing: onTap == null ? null : const Icon(Icons.chevron_right),
    );
  }
}
