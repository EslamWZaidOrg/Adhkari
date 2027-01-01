import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/app/back_fallback.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/location.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/prayer/city_button.dart';
import 'package:adhkari/features/prayer/countdown.dart';
import 'package:adhkari/features/prayer/locate.dart';
import 'package:adhkari/features/prayer/qibla_card.dart';
import 'package:adhkari/features/prayer/time_zones.dart';
import 'package:adhkari/features/reminders/adhan_button.dart';
import 'package:adhkari/features/reminders/on_time.dart';
import 'package:adhkari/features/reminders/prayer_editor.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The times of the day, the next prayer and the qibla. It is the prayer tab,
/// and also opens on its own from the home screen, a notification or a link.
class PrayerTimesScreen extends ConsumerWidget {
  const PrayerTimesScreen({this.tab = false, super.key});

  final bool tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prayer = ref.watch(settingsProvider.select((s) => s.prayer));
    final body = prayer == null ? const _NoCity() : _Times(prayer);
    if (tab) {
      return Scaffold(
        appBar: AppBar(
          title: Text(l10n.tabPrayer),
          actions: const [_AdhanAction()],
        ),
        body: body,
      );
    }
    return BackFallback(
      location: AppRoutes.home,
      title: l10n.prayerTimes,
      actions: const [_AdhanAction()],
      body: body,
    );
  }
}

/// The adhan at the top, clear of the edge of the screen.
class _AdhanAction extends StatelessWidget {
  const _AdhanAction();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsetsDirectional.only(end: AppSpacing.unit),
    child: AdhanButton(labelled: true),
  );
}

/// Before a city is chosen: what the screen will give, and one button.
class _NoCity extends StatelessWidget {
  const _NoCity();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final large = hasLargeText(context);
    Widget line(IconData icon, String text) => Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 12),
      child: Row(
        children: [
          if (!large) ...[IconTile(icon, size: 40), const SizedBox(width: 12)],
          Expanded(child: Text(text, style: theme.bodyMedium)),
        ],
      ),
    );
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screenMargin,
          AppSpacing.unit * 2,
          AppSpacing.screenMargin,
          AppSpacing.unit * 2 + MediaQuery.paddingOf(context).bottom,
        ),
        child: AppEntrance(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: IconTile(AppIcons.sun, size: 96)),
              const SizedBox(height: 24),
              Semantics(
                header: true,
                child: Text(
                  l10n.prayerWelcomeTitle,
                  textAlign: TextAlign.center,
                  style: theme.headlineSmall,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.prayerIntro,
                textAlign: TextAlign.center,
                style: theme.bodySmall,
              ),
              const SizedBox(height: 24),
              line(AppIcons.clock, l10n.prayerWelcomeTimes),
              line(AppIcons.compass, l10n.prayerWelcomeQibla),
              line(AppIcons.bell, l10n.prayerWelcomeAlerts),
              const SizedBox(height: 12),
              const LocateButton(),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => context.push(AppRoutes.cities),
                child: Text(l10n.chooseCity),
              ),
            ],
          ),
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
    final upcoming = upcomingPrayer(prayer, now);
    final nextAt = upcoming.at;
    // After the last prayer of the day, the list is the one of tomorrow.
    final tomorrow = upcoming.day.values.first.day != now.day;
    // Large text needs the room that the icons of the rows would take.
    final large = hasLargeText(context);
    void change(PrayerSettings Function(PrayerSettings) edit) => ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(prayer: edit(s.prayer!)));

    return ListView(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenMargin,
        8,
        AppSpacing.screenMargin,
        AppSpacing.unit * 4 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        AppEntrance(
          child: _Hero(prayer: prayer, next: upcoming.next, nextAt: nextAt),
        ),
        if (prayer.city.located && prayer.city.nearKm > farFromCitiesKm)
          _Note(l10n.locFar(settings.number(prayer.city.nearKm.round()))),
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
        SectionHeader(
          tomorrow ? l10n.prayerTomorrowTimes : l10n.prayerTodayTimes,
        ),
        const SizedBox(height: 8),
        AppEntrance(
          index: 1,
          child: ListGroup(
            children: [
              for (final MapEntry(key: time, value: at) in upcoming.day.entries)
                _TimeRow(
                  name: l10n.prayerName(time),
                  time: l10n.timeOf(at, settings),
                  next: at == nextAt,
                  past: !at.isAfter(now),
                  // Sunrise is not a prayer.
                  bell: time == PrayerTime.sunrise
                      ? null
                      : _Bell(time, on: settings.prayerAlerts.rings(time)),
                  onTap: time == PrayerTime.sunrise
                      ? null
                      : () => context.push(AppRoutes.prayerGuide(time)),
                ),
            ],
          ),
        ),
        _Note(l10n.guideHint),
        const SizedBox(height: 16),
        AppEntrance(
          index: 2,
          child: QiblaCard(
            prayer.city,
            key: ValueKey((prayer.city.latitude, prayer.city.longitude)),
          ),
        ),
        const SizedBox(height: 16),
        ListGroup(
          children: [
            NavRow(
              icon: large ? null : AppIcons.calendar,
              title: l10n.monthTimetable,
              onTap: () => context.push(AppRoutes.prayerMonth),
            ),
            NavRow(
              icon: large ? null : AppIcons.bell,
              title: l10n.prayerAlertsHeader,
              subtitle: settings.prayerAlerts.enabled
                  ? l10n.prayerAlertsOn
                  : l10n.prayerAlertsOff,
              onTap: () => context.push(AppRoutes.reminders),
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
              // Only for who switched it on, so that it can be switched off.
              if (prayer.hanafi)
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
              icon: large ? null : AppIcons.city,
              title: l10n.changeCity,
              onTap: () => context.push(AppRoutes.cities),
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

/// How much of the way from the prayer before to the next one has passed.
double _passed(PrayerSettings prayer, DateTime now, DateTime nextAt) {
  DateTime? before;
  for (var offset = -1; offset <= 0; offset++) {
    final day = prayer.timesOn(DateTime(now.year, now.month, now.day + offset));
    for (final MapEntry(:key, :value) in day.entries) {
      if (key != PrayerTime.sunrise && !value.isAfter(now)) before = value;
    }
  }
  if (before == null) return 0;
  final whole = nextAt.difference(before).inSeconds;
  return whole <= 0 ? 0 : (now.difference(before).inSeconds / whole);
}

/// The city, the dates, and the next prayer with the time left.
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
    final name = l10n.prayerName(next);
    final countdown = countdownLabel(l10n, settings, now, nextAt);
    final time = l10n.timeOf(nextAt, settings);

    return AppCard(
      variant: AppCardVariant.hero,
      padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // With large text the refresh takes a line of its own.
          Flex(
            direction: hasLargeText(context) ? Axis.vertical : Axis.horizontal,
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: hasLargeText(context)
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              Flexible(
                fit: hasLargeText(context) ? FlexFit.loose : FlexFit.tight,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  heightFactor: 1,
                  // The button has room of its own, so its mark lines up.
                  child: Transform.translate(
                    offset: Offset(
                      Directionality.of(context) == TextDirection.rtl ? 8 : -8,
                      0,
                    ),
                    child: CityButton(prayer.city),
                  ),
                ),
              ),
              if (prayer.city.located)
                const LocateButton(compact: true, again: true),
            ],
          ),
          if (!prayer.city.located) const LocateButton(compact: true),
          Text(
            [
              l10n.date(now, settings, format: 'EEEE d MMMM'),
              l10n.hijriDate(now, settings, ref.watch(hijriShiftProvider)),
            ].join(hasLargeText(context) ? '\n' : ' · '),
            style: theme.bodySmall,
          ),
          const SizedBox(height: 16),
          // TalkBack reads the next prayer as one sentence.
          Semantics(
            container: true,
            label: l10n.prayerSummary(
              l10n.nextPrayerTitle,
              name,
              time,
              countdown,
            ),
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l10n.nextPrayerTitle, style: theme.bodySmall),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: 16,
                    children: [
                      Text(name, style: theme.displaySmall),
                      Text(
                        time,
                        style: theme.headlineMedium?.copyWith(
                          color: colors.gold,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _Passed(_passed(prayer, now, nextAt)),
                  const SizedBox(height: 8),
                  Text(
                    countdown,
                    textAlign: TextAlign.center,
                    style: theme.titleMedium?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A gold line that fills from the start as the next prayer comes.
class _Passed extends StatelessWidget {
  const _Passed(this.value);

  final double value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: ColoredBox(
        color: colors.border,
        child: SizedBox(
          height: 8,
          child: FractionallySizedBox(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: value.clamp(0.02, 1),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: colors.goldGradient,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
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
    required this.onTap,
  });

  final String name;
  final String time;
  final bool next;
  final bool past;
  final Widget? bell;
  final VoidCallback? onTap;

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
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 4, 4),
          child: Row(
            children: [
              Expanded(
                // The name and the time are read as one.
                child: MergeSemantics(
                  // A button to TalkBack too, not only to a finger.
                  child: Semantics(
                    button: onTap != null,
                    child: InkWell(
                      onTap: onTap,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Align(
                          heightFactor: 1,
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
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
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
