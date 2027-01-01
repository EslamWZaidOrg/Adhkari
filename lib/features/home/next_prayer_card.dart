import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/prayer/countdown.dart';
import 'package:adhkari/features/reminders/adhan_button.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The next prayer with its countdown, the times of its day and the way to the
/// qibla. Without a chosen city it invites to choose one.
class NextPrayerCard extends ConsumerWidget {
  const NextPrayerCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prayer = ref.watch(settingsProvider.select((s) => s.prayer));
    return prayer == null ? const _Invitation() : _Next(prayer);
  }
}

class _Invitation extends StatelessWidget {
  const _Invitation();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    return _Frame(
      onTap: () => context.push(AppRoutes.cities),
      top: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!hasLargeText(context)) ...[
            const IconTile(AppIcons.mosque),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.prayerTimes, style: theme.titleMedium),
                const SizedBox(height: 4),
                Text(l10n.prayerIntro, style: theme.bodySmall),
                const SizedBox(height: 8),
                Text(
                  l10n.chooseCity,
                  style: theme.labelLarge?.copyWith(
                    color: colors.gold,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const AdhanButton(),
        ],
      ),
    );
  }
}

/// The card of the prayers: what is in [top] leads on with a tap, and the
/// qibla has its own button at the foot.
class _Frame extends StatelessWidget {
  const _Frame({required this.top, required this.onTap, this.more});

  final Widget top;
  final VoidCallback onTap;

  /// A second way on, beside the qibla.
  final Widget? more;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final qibla = FilledButton.tonalIcon(
      onPressed: () => context.push(AppRoutes.qibla),
      style: FilledButton.styleFrom(
        backgroundColor: context.colors.gold.withValues(alpha: 0.14),
        foregroundColor: context.colors.text,
      ),
      icon: const Icon(AppIcons.compass, size: AppIconSize.inline),
      label: Text(l10n.qibla),
    );
    final more = this.more;
    return AppCard(
      padding: EdgeInsetsDirectional.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            button: true,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppRadius.large),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 12),
                child: top,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 16),
            child: more == null
                ? qibla
                : hasLargeText(context) ||
                      MediaQuery.sizeOf(context).width < 340
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [qibla, const SizedBox(height: 4), more],
                  )
                : Row(
                    children: [
                      Expanded(child: qibla),
                      const SizedBox(width: 8),
                      Expanded(child: more),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _Next extends ConsumerWidget {
  const _Next(this.prayer);

  final PrayerSettings prayer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final settings = ref.watch(settingsProvider);
    final now = ref.watch(nowProvider);
    final upcoming = upcomingPrayer(prayer, now);
    final large = hasLargeText(context);

    final name = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.nextPrayerTitle, style: theme.bodySmall),
        Text(l10n.prayerName(upcoming.next), style: theme.headlineMedium),
      ],
    );
    final time = Column(
      crossAxisAlignment: large
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l10n.timeOf(upcoming.at, settings),
          style: theme.headlineMedium?.copyWith(
            color: colors.gold,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.gold.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(AppRadius.small),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 10,
              vertical: 3,
            ),
            child: Text(
              countdownLabel(l10n, settings, now, upcoming.at),
              style: theme.labelMedium,
            ),
          ),
        ),
      ],
    );

    return _Frame(
      onTap: () => context.push(AppRoutes.prayerTimes),
      more: OutlinedButton(
        onPressed: () => context.push(AppRoutes.prayerTimes),
        child: Text(l10n.homeAllTimes, textAlign: TextAlign.center),
      ),
      top: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 16,
                  runSpacing: 8,
                  children: [name, time],
                ),
              ),
              const SizedBox(width: 4),
              const AdhanButton(),
            ],
          ),
          const Padding(
            padding: EdgeInsetsDirectional.symmetric(vertical: 12),
            child: Divider(height: 1),
          ),
          _Strip(day: upcoming.day, next: upcoming.next),
        ],
      ),
    );
  }
}

/// The six times side by side in equal cells, or in two rows of three when the
/// text is large. The next one has a pill around it and is bold.
class _Strip extends ConsumerWidget {
  const _Strip({required this.day, required this.next});

  final Map<PrayerTime, DateTime> day;
  final PrayerTime next;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;

    Widget item(PrayerTime time, DateTime at) {
      final marked = time == next;
      final style = theme.labelSmall!.copyWith(
        color: marked ? colors.text : colors.textSecondary,
        fontWeight: marked ? FontWeight.w600 : FontWeight.w500,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
      return DecoratedBox(
        key: marked ? const ValueKey('next-in-strip') : null,
        decoration: BoxDecoration(
          color: marked ? colors.gold.withValues(alpha: 0.14) : null,
          border: Border.all(
            color: marked ? colors.gold : colors.border.withValues(alpha: 0),
          ),
          borderRadius: BorderRadius.circular(AppRadius.small),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 2,
            vertical: 4,
          ),
          // A narrow cell makes its words smaller and never breaks them.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.prayerName(time), style: style),
                // Without AM and PM: the order of the day tells them apart,
                // and the next one is written in full above.
                Text(l10n.timeOf(at, settings).split(' ').first, style: style),
              ],
            ),
          ),
        ),
      );
    }

    final entries = day.entries.toList();
    final perRow = hasLargeText(context) ? 3 : entries.length;
    return Column(
      spacing: 8,
      children: [
        for (var first = 0; first < entries.length; first += perRow)
          Row(
            children: [
              for (final MapEntry(:key, :value)
                  in entries.skip(first).take(perRow))
                Expanded(child: item(key, value)),
            ],
          ),
      ],
    );
  }
}
