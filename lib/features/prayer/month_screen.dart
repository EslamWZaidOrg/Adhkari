import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/hijri.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/prayer/time_zones.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The six times of every day of a month: a table where it fits, and one card
/// for each day with large text or in senior mode.
class PrayerMonthScreen extends ConsumerStatefulWidget {
  const PrayerMonthScreen({super.key});

  @override
  ConsumerState<PrayerMonthScreen> createState() => _PrayerMonthScreenState();
}

/// The fast starts at Fajr and ends at Maghrib, so these two stand out.
bool _standsOut(PrayerTime time) =>
    time == PrayerTime.fajr || time == PrayerTime.maghrib;

/// The width that the table needs for text of the normal size.
const _tableWidth = 280.0;

class _PrayerMonthScreenState extends ConsumerState<PrayerMonthScreen> {
  int _offset = 0;
  final _today = GlobalKey();

  /// The month and layout that were already scrolled to today.
  (DateTime, bool)? _scrolled;

  void _showToday(DateTime month, bool table) {
    if (_scrolled == (month, table)) return;
    _scrolled = (month, table);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final today = _today.currentContext;
      if (today != null && today.mounted) {
        // A card can be taller than the screen, so it starts at the top.
        Scrollable.ensureVisible(today, alignment: table ? 0.25 : 0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final prayer = settings.prayer;
    final now = ref.watch(nowProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.monthTitle)),
      body: prayer == null
          ? Center(
              child: Padding(
                padding: const EdgeInsetsDirectional.all(
                  AppSpacing.screenMargin,
                ),
                child: FilledButton(
                  onPressed: () => context.push(AppRoutes.cities),
                  child: Text(l10n.chooseCity),
                ),
              ),
            )
          : LayoutBuilder(
              builder: (context, constraints) =>
                  _month(context, constraints, prayer, settings, now),
            ),
    );
  }

  Widget _month(
    BuildContext context,
    BoxConstraints constraints,
    PrayerSettings prayer,
    AppSettings settings,
    DateTime now,
  ) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final month = DateTime(now.year, now.month + _offset);
    final length = DateTime(month.year, month.month + 1, 0).day;
    final shift = ref.watch(hijriShiftProvider);
    final width = constraints.maxWidth - AppSpacing.screenMargin * 2;
    final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
    final table = !settings.seniorMode && scale <= width / _tableWidth * 1.05;
    _showToday(month, table);

    final days = [
      for (var day = 1; day <= length; day++)
        _Day(
          key: day == now.day && _offset == 0 ? _today : null,
          date: DateTime(month.year, month.month, day),
          prayer: prayer,
          settings: settings,
          shift: shift,
          today: day == now.day && _offset == 0,
          table: table,
        ),
    ];
    final header = _MonthHeader(
      month: month,
      length: length,
      settings: settings,
      shift: shift,
      onChanged: (step) => setState(() => _offset += step),
    );
    final notes = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 0),
      child: Text(
        [
          if (table) l10n.monthNote,
          if (isOtherTimeZone(prayer.city, now)) l10n.otherTimeZone,
          l10n.prayerTimesNote,
        ].join('\n'),
        style: theme.bodySmall,
      ),
    );
    const margin = AppSpacing.screenMargin;
    final bottom = AppSpacing.unit * 3 + MediaQuery.paddingOf(context).bottom;

    // A new list for every month, which starts at its top.
    final list = SingleChildScrollView(
      key: ValueKey((month, table)),
      padding: EdgeInsetsDirectional.fromSTEB(margin, 0, margin, bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!table) ...[header, const SizedBox(height: 8)],
          if (table)
            AppCard(
              padding: EdgeInsetsDirectional.zero,
              child: Column(
                children: [
                  for (final (i, day) in days.indexed) ...[
                    if (i > 0) const Divider(height: 1),
                    day,
                  ],
                ],
              ),
            )
          else
            for (final day in days) ...[day, const SizedBox(height: 12)],
          notes,
        ],
      ),
    );
    if (!table) return list;
    // The month and the names of the columns stay while the days scroll.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: margin),
          child: Column(children: [header, const _ColumnNames()]),
        ),
        Expanded(child: list),
      ],
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.month,
    required this.length,
    required this.settings,
    required this.shift,
    required this.onChanged,
  });

  final DateTime month;
  final int length;
  final AppSettings settings;
  final int Function(DateTime date) shift;
  final ValueChanged<int> onChanged;

  String _hijriMonths(AppLocalizations l10n) {
    HijriDate at(int day) {
      final date = DateTime(month.year, month.month, day);
      return hijriDateOf(date, adjustment: shift(date));
    }

    final first = at(1);
    final last = at(length);
    String label(String name, int year) =>
        l10n.hijriMonthYear(name, settings.number(year));
    final from = l10n.hijriMonthName(first.month);
    final to = l10n.hijriMonthName(last.month);
    if (first.year != last.year) {
      return '${label(from, first.year)} – ${label(to, last.year)}';
    }
    return label(first.month == last.month ? from : '$from – $to', first.year);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    return Row(
      children: [
        IconButton(
          onPressed: () => onChanged(-1),
          tooltip: l10n.previousMonth,
          icon: const Icon(AppIcons.previous),
        ),
        Expanded(
          child: Column(
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.date(month, settings, format: 'MMMM y'),
                  textAlign: TextAlign.center,
                  style: theme.titleLarge,
                ),
              ),
              Text(
                _hijriMonths(l10n),
                textAlign: TextAlign.center,
                style: theme.bodySmall,
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => onChanged(1),
          tooltip: l10n.nextMonth,
          icon: const Icon(AppIcons.next),
        ),
      ],
    );
  }
}

/// One line of the table. Fajr and Maghrib have a faint band under them.
class _Columns extends StatelessWidget {
  const _Columns({required this.day, required this.times});

  final Widget day;
  final List<Widget> times;

  @override
  Widget build(BuildContext context) {
    final band = context.colors.gold.withValues(alpha: 0.09);
    Widget cell(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 6),
      child: Center(
        child: FittedBox(fit: BoxFit.scaleDown, child: child),
      ),
    );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 9, child: cell(day)),
          for (final (i, time) in PrayerTime.values.indexed)
            Expanded(
              flex: 10,
              child: ColoredBox(
                color: _standsOut(time) ? band : Colors.transparent,
                child: cell(times[i]),
              ),
            ),
        ],
      ),
    );
  }
}

class _ColumnNames extends StatelessWidget {
  const _ColumnNames();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final style = Theme.of(context).textTheme.labelMedium!;
    // Every row is read with its names, so these would only repeat them.
    return ExcludeSemantics(
      child: Padding(
        // As wide as the inside of the card under it.
        padding: const EdgeInsets.fromLTRB(1, 8, 1, 4),
        child: _Columns(
          day: Text(
            l10n.monthDay,
            style: style.copyWith(color: colors.textSecondary),
          ),
          times: [
            for (final time in PrayerTime.values)
              Text(
                l10n.prayerName(time),
                style: style.copyWith(
                  color: _standsOut(time) ? colors.gold : colors.textSecondary,
                  fontWeight: _standsOut(time)
                      ? FontWeight.w600
                      : FontWeight.w500,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.date,
    required this.prayer,
    required this.settings,
    required this.shift,
    required this.today,
    required this.table,
    super.key,
  });

  final DateTime date;
  final PrayerSettings prayer;
  final AppSettings settings;
  final int Function(DateTime date) shift;
  final bool today;
  final bool table;

  /// Without "AM" and "PM", which the columns make clear.
  String _short(DateTime time) {
    final minute = time.minute;
    return '${settings.number((time.hour + 11) % 12 + 1)}:'
        '${minute < 10 ? settings.number(0) : ''}${settings.number(minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final times = prayer.timesOn(date);
    final name = l10n.date(date, settings, format: 'EEEE d MMMM');
    final hijri = l10n.hijriDate(date, settings, shift);
    final spoken = [
      if (today) l10n.today,
      name,
      hijri,
      for (final MapEntry(key: time, value: at) in times.entries)
        '${l10n.prayerName(time)} ${l10n.timeOf(at, settings)}',
    ].join('، ');
    const figures = [FontFeature.tabularFigures()];
    final label = Text(
      l10n.today,
      style: theme.labelMedium?.copyWith(color: colors.gold),
    );

    final Widget content;
    if (table) {
      final hijriDay = hijriDateOf(date, adjustment: shift(date)).day;
      final row = _Columns(
        day: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              settings.number(date.day),
              style: theme.titleMedium?.copyWith(
                height: 1.2,
                color: today ? colors.gold : colors.text,
              ),
            ),
            Text(
              settings.number(hijriDay),
              style: theme.bodySmall?.copyWith(height: 1.2),
            ),
          ],
        ),
        times: [
          for (final MapEntry(key: time, value: at) in times.entries)
            Text(
              _short(at),
              style: theme.labelMedium?.copyWith(
                fontWeight: today || _standsOut(time)
                    ? FontWeight.w600
                    : FontWeight.w400,
                fontFeatures: figures,
              ),
            ),
        ],
      );
      content = today
          ? DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: Border.all(color: colors.gold, width: 1.5),
              ),
              child: ColoredBox(
                color: colors.gold.withValues(alpha: 0.08),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: label,
                    ),
                    row,
                  ],
                ),
              ),
            )
          : row;
    } else {
      final card = AppCard(
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (today) label,
              Text(name, style: theme.titleMedium),
              Text(hijri, style: theme.bodySmall),
              const SizedBox(height: 8),
              for (final MapEntry(key: time, value: at) in times.entries)
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 16,
                    children: [
                      for (final text in [
                        l10n.prayerName(time),
                        l10n.timeOf(at, settings),
                      ])
                        Text(
                          text,
                          style: theme.bodyLarge?.copyWith(
                            color: _standsOut(time) ? colors.gold : null,
                            fontWeight: _standsOut(time)
                                ? FontWeight.w600
                                : FontWeight.w400,
                            fontFeatures: figures,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
      content = today
          ? DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: Border.all(color: colors.gold, width: 1.5),
                borderRadius: BorderRadius.circular(AppRadius.large),
              ),
              child: card,
            )
          : card;
    }
    return Semantics(
      container: true,
      label: spoken,
      child: ExcludeSemantics(child: content),
    );
  }
}
