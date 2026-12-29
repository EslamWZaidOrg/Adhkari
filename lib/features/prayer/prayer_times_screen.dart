import 'package:adhkari/features/reminders/on_time.dart';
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
import 'package:adhkari/features/prayer/time_zones.dart';
import 'package:adhkari/features/reminders/prayer_editor.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class PrayerTimesScreen extends ConsumerWidget {
  const PrayerTimesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prayer = ref.watch(settingsProvider.select((s) => s.prayer));
    return Scaffold(
      appBar: AppBar(title: Text(l10n.prayerTimes)),
      body: prayer == null ? const _NoCity() : _Times(prayer),
    );
  }
}

class _NoCity extends StatelessWidget {
  const _NoCity();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: StarMedallion(
                size: 160,
                child: Icon(
                  AppIcons.clock,
                  size: AppIconSize.feature,
                  color: context.colors.gold,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              l10n.prayerIntro,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => context.push(AppRoutes.cities),
              child: Text(l10n.chooseCity),
            ),
          ],
        ),
      ),
    );
  }
}

class _Times extends ConsumerWidget {
  const _Times(this.prayer);

  final PrayerSettings prayer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final now = ref.watch(nowProvider);
    final (next, nextAt) = prayer.nextAfter(now);
    // Large text needs the room that the icons of the rows would take.
    final large = hasLargeText(context);
    void change(PrayerSettings Function(PrayerSettings) edit) => ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(prayer: edit(s.prayer!)));

    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenMargin,
        8,
        AppSpacing.screenMargin,
        AppSpacing.unit * 4,
      ),
      children: [
        AppEntrance(
          child: _Hero(prayer: prayer, next: next, nextAt: nextAt),
        ),
        if (isOtherTimeZone(prayer.city, now)) ...[
          const SizedBox(height: 16),
          AppCard(
            variant: AppCardVariant.outlined,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(AppIcons.info, color: context.colors.gold),
                const SizedBox(width: 12),
                Expanded(child: Text(l10n.otherTimeZone)),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        AppEntrance(
          index: 1,
          child: ListGroup(
            children: [
              for (final MapEntry(key: time, value: at)
                  in prayer.timesOn(now).entries)
                _TimeRow(
                  name: l10n.prayerName(time),
                  time: l10n.timeOf(at, settings),
                  next: at == nextAt,
                  past: !at.isAfter(now),
                  // Sunrise is not a prayer.
                  bell: time == PrayerTime.sunrise
                      ? null
                      : _Bell(time, on: settings.prayerAlerts.rings(time)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ListGroup(
          children: [
            NavRow(
              icon: large ? null : AppIcons.compass,
              title: l10n.qibla,
              onTap: () => context.push(AppRoutes.qibla),
            ),
            NavRow(
              icon: large ? null : AppIcons.calendar,
              title: l10n.monthTimetable,
              onTap: () => context.push(AppRoutes.prayerMonth),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _Note(l10n.prayerTimesNote),
        if (settings.prayerAlerts.enabled) _Note(l10n.prayerAlertsNote),
        const OnTimeCard(),
        const SizedBox(height: 24),
        SectionHeader(l10n.calculationSettings),
        const SizedBox(height: 8),
        // The same gap after the icons in all the rows.
        ListTileTheme.merge(
          horizontalTitleGap: 12,
          child: ListGroup(
            children: [
              NavRow(
                icon: large ? null : AppIcons.calculate,
                title: l10n.calculationMethod,
                subtitle: l10n.methodName(prayer.method.name),
                onTap: () async {
                  final picked = await showDialog<PrayerMethod>(
                    context: context,
                    builder: (_) => _MethodDialog(prayer.method),
                  );
                  if (picked != null) change((p) => p.copyWith(method: picked));
                },
              ),
              SwitchListTile(
                contentPadding: _rowPadding,
                secondary: large
                    ? null
                    : const IconTile(AppIcons.sun, size: 40),
                title: Text(l10n.hanafiAsr),
                subtitle: Text(l10n.hanafiAsrNote),
                value: prayer.hanafi,
                onChanged: (on) => change((p) => p.copyWith(hanafi: on)),
              ),
              ExpansionTile(
                tilePadding: _rowPadding,
                leading: large ? null : const IconTile(AppIcons.tune, size: 40),
                title: Text(l10n.adjustTimes),
                children: [
                  for (final time in PrayerTime.values)
                    _Adjust(
                      time: time,
                      minutes: prayer.adjustments[time] ?? 0,
                      settings: settings,
                      onChanged: (minutes) => change(
                        (p) => p.copyWith(
                          adjustments: {...p.adjustments, time: minutes},
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (prayer.method == PrayerMethod.ummAlQura) _Note(l10n.ummAlQuraNote),
        const SizedBox(height: 16),
        ListGroup(
          children: [
            NavRow(
              icon: large ? null : AppIcons.bell,
              title: l10n.notifications,
              onTap: () => context.push(AppRoutes.reminders),
            ),
            NavRow(
              icon: large ? null : AppIcons.cityOff,
              title: l10n.removeCity,
              // It acts here and leads nowhere, so no arrow.
              trailing: const SizedBox.shrink(),
              onTap: () => ref
                  .read(settingsProvider.notifier)
                  .change((s) => s.withoutCity()),
            ),
          ],
        ),
      ],
    );
  }
}

const _rowPadding = EdgeInsetsDirectional.symmetric(horizontal: 16);

/// The city, the dates and the next prayer in the middle of the star.
class _Hero extends ConsumerWidget {
  const _Hero({required this.prayer, required this.next, required this.nextAt});

  final PrayerSettings prayer;
  final PrayerTime next;
  final DateTime nextAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final settings = ref.watch(settingsProvider);
    final now = ref.watch(nowProvider);
    final large = hasLargeText(context);
    final name = l10n.prayerName(next);
    final countdown = countdownLabel(l10n, settings, now, nextAt);
    final time = l10n.timeOf(nextAt, settings);
    final inside = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(name, style: theme.headlineMedium),
        Text(countdown, textAlign: TextAlign.center, style: theme.bodySmall),
      ],
    );

    return AppCard(
      variant: AppCardVariant.hero,
      padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 8, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          l10n.cityName(prayer.city),
                          style: theme.titleLarge,
                        ),
                      ),
                      Text(
                        l10n.date(now, settings, format: 'EEEE d MMMM'),
                        style: theme.bodySmall,
                      ),
                      Text(
                        l10n.hijriDate(now, settings),
                        style: theme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                onPressed: () => context.push(AppRoutes.cities),
                tooltip: l10n.changeCity,
                icon: Icon(AppIcons.edit, color: colors.gold),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            // TalkBack reads the middle of the star as one sentence.
            child: Semantics(
              container: true,
              label: l10n.prayerSummary(
                l10n.nextPrayerTitle,
                name,
                time,
                countdown,
              ),
              child: ExcludeSemantics(
                child: Column(
                  children: [
                    // Large text would only shrink inside the star, so it
                    // moves below.
                    StarMedallion(
                      size: large ? 128 : 224,
                      child: large ? null : inside,
                    ),
                    const SizedBox(height: 12),
                    if (large) inside,
                    Text(
                      time,
                      style: theme.titleLarge?.copyWith(
                        color: colors.gold,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One time of the day. The next one has a gold edge, a label and bold text;
/// the past ones are quieter.
class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.name,
    required this.time,
    required this.next,
    required this.past,
    required this.bell,
  });

  final String name;
  final String time;
  final bool next;
  final bool past;
  final Widget? bell;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final style = theme.titleMedium!.copyWith(
      color: past ? colors.textSecondary : colors.text,
      fontWeight: next
          ? FontWeight.w600
          : past
          ? FontWeight.w400
          : FontWeight.w500,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: next ? colors.gold.withValues(alpha: 0.08) : null,
        border: next
            ? BorderDirectional(start: BorderSide(color: colors.gold, width: 3))
            : null,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 4, 4),
          child: Row(
            children: [
              Expanded(
                // The name and the time are read as one.
                child: MergeSemantics(
                  child: SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 16,
                      children: [
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name, style: style),
                            if (next)
                              Text(
                                l10n.nextLabel,
                                style: theme.labelMedium?.copyWith(
                                  color: colors.gold,
                                ),
                              ),
                          ],
                        ),
                        Text(
                          time,
                          style: style.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              SizedBox(width: 48, child: bell),
            ],
          ),
        ),
      ),
    );
  }
}

/// Turns the notification of one prayer on or off.
class _Bell extends ConsumerWidget {
  const _Bell(this.prayer, {required this.on});

  final PrayerTime prayer;
  final bool on;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final name = l10n.prayerName(prayer);
    final colors = context.colors;
    return IconButton(
      onPressed: () => togglePrayerAlert(context, ref, on: !on, prayer: prayer),
      tooltip: on ? l10n.prayerAlertOn(name) : l10n.prayerAlertOff(name),
      color: on ? colors.gold : colors.textSecondary,
      // The shape says it too, not only the color.
      icon: Icon(on ? AppIcons.bellActive : AppIcons.bellOff),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 0),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall),
  );
}

class _MethodDialog extends StatelessWidget {
  const _MethodDialog(this.current);

  final PrayerMethod current;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SimpleDialog(
      title: Text(l10n.calculationMethod),
      children: [
        for (final method in PrayerMethod.values)
          ListTile(
            title: Text(l10n.methodName(method.name)),
            selected: method == current,
            trailing: method == current ? const Icon(AppIcons.check) : null,
            onTap: () => Navigator.of(context).pop(method),
          ),
      ],
    );
  }
}

class _Adjust extends StatelessWidget {
  const _Adjust({
    required this.time,
    required this.minutes,
    required this.settings,
    required this.onChanged,
  });

  final PrayerTime time;
  final int minutes;
  final AppSettings settings;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = l10n.prayerName(time);
    final sign = minutes > 0
        ? '+'
        : minutes < 0
        ? '-'
        : '';
    // The mark keeps the sign on the left of the digits in both directions.
    final value = '\u200E$sign${settings.number(minutes.abs())}';
    // The buttons move below the name when both do not fit.
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 2, 4, 2),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(name, style: Theme.of(context).textTheme.bodyLarge),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: minutes > -PrayerSettings.maxAdjustment
                      ? () => onChanged(minutes - 1)
                      : null,
                  tooltip: l10n.minuteLess(name),
                  icon: const Icon(AppIcons.remove),
                ),
                Text(l10n.minutesShift(value)),
                IconButton(
                  onPressed: minutes < PrayerSettings.maxAdjustment
                      ? () => onChanged(minutes + 1)
                      : null,
                  tooltip: l10n.minuteMore(name),
                  icon: const Icon(AppIcons.add),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
