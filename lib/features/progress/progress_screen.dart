import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/hijri.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final readingDaysProvider = StreamProvider<Set<String>>(
  (ref) => ref.watch(databaseProvider).watchReadingDays(),
);

/// Days without reading after which the user is welcomed back.
const _absenceDays = 3;

/// True after a few days away, until something is read today.
final isReturningProvider = Provider<bool>((ref) {
  final days = ref.watch(readingDaysProvider).value;
  if (days == null || days.isEmpty) return false;
  final last = days.reduce((a, b) => a.compareTo(b) > 0 ? a : b);
  return daysBetween(last, ref.watch(todayProvider)) >= _absenceDays;
});

/// The wirds finished on each day.
final completedWirdsProvider = StreamProvider<Map<String, Set<WirdKind>>>((
  ref,
) {
  final db = ref.watch(databaseProvider);
  final query = db.select(db.sessions)..where((t) => t.completedAt.isNotNull());
  return query.watch().map((rows) {
    final days = <String, Set<WirdKind>>{};
    for (final row in rows) {
      final kind = WirdKind.fromCategory(row.kind);
      if (kind != null) (days[row.day] ??= {}).add(kind);
    }
    return days;
  });
});

/// A quiet month view. No streaks, no scores.
class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key});

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  int _offset = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final settings = ref.watch(settingsProvider);
    // _hijriMonths reads it: watched here so that a new one redraws.
    ref.watch(hijriShiftProvider);
    final content = ref.watch(contentProvider);
    final today = ref.watch(todayProvider);
    final days = ref.watch(readingDaysProvider).value ?? const <String>{};
    final completed =
        ref.watch(completedWirdsProvider).value ??
        const <String, Set<WirdKind>>{};
    final now = parseDayKey(today);
    final month = DateTime(now.year, now.month + _offset);
    final length = DateTime(month.year, month.month + 1, 0).day;
    // The week starts on Saturday.
    final leading = (month.weekday + 1) % 7;
    final prefix = dayKey(month).substring(0, 7);
    final readThisMonth = days.where((d) => d.startsWith(prefix)).length;
    final doneThisMonth = completed.entries
        .where((e) => e.key.startsWith(prefix))
        .fold(0, (sum, e) => sum + e.value.length);
    final cells = [
      for (var i = 0; i < leading; i++) null,
      for (var d = 1; d <= length; d++) DateTime(month.year, month.month, d),
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.yourDays)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screenMargin,
          AppSpacing.unit,
          AppSpacing.screenMargin,
          AppSpacing.unit * 4,
        ),
        children: [
          AppEntrance(
            child: AppCard(
              padding: const EdgeInsetsDirectional.fromSTEB(6, 8, 6, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => setState(() => _offset--),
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
                              _hijriMonths(l10n, settings, month, length),
                              textAlign: TextAlign.center,
                              style: theme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: _offset < 0
                            ? () => setState(() => _offset++)
                            : null,
                        tooltip: l10n.nextMonth,
                        icon: const Icon(AppIcons.next),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ExcludeSemantics(
                    child: Row(
                      children: [
                        for (var i = 0; i < 7; i++)
                          Expanded(
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  // 2000-01-01 was a Saturday.
                                  l10n.date(
                                    DateTime(2000, 1, 1 + i),
                                    settings,
                                    format: 'ccccc',
                                  ),
                                  style: theme.labelMedium?.copyWith(
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Divider(height: 16),
                  ),
                  for (var week = 0; week < cells.length; week += 7)
                    Row(
                      children: [
                        for (final date in cells.sublist(week, week + 7))
                          Expanded(
                            child: date == null
                                ? const SizedBox.shrink()
                                : _Day(
                                    date: date,
                                    read: days.contains(dayKey(date)),
                                    completed: completed[dayKey(date)] ?? {},
                                    isToday: dayKey(date) == today,
                                    settings: settings,
                                  ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.unit * 2),
          AppEntrance(
            index: 1,
            child: _Legend([
              (const _DayDisc(read: true), l10n.readLegend),
              (const _DayDisc(isToday: true), l10n.today),
              for (final kind in WirdKind.values)
                if (content.has(kind))
                  (_WirdMark(kind, size: 10), l10n.wirdName(kind)),
            ]),
          ),
          if (readThisMonth > 0) ...[
            const SizedBox(height: AppSpacing.unit * 3),
            AppEntrance(
              index: 2,
              child: _Summary([
                (settings.number(readThisMonth), l10n.statDaysRead),
                if (doneThisMonth > 0)
                  (settings.number(doneThisMonth), l10n.statWirdsDone),
              ]),
            ),
          ],
          const SizedBox(height: AppSpacing.unit * 3),
          AppEntrance(
            index: 3,
            child: _LastWeek(
              today: now,
              completed: completed,
              wirds: WirdKind.values.where(content.has).length,
              settings: settings,
            ),
          ),
          const SizedBox(height: AppSpacing.unit * 3),
          const GoldDivider(),
          const SizedBox(height: AppSpacing.unit),
          Text(
            l10n.daysNote,
            textAlign: TextAlign.center,
            style: theme.bodyMedium?.copyWith(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }

  /// The Hijri month or months that the Gregorian [month] runs over.
  String _hijriMonths(
    AppLocalizations l10n,
    AppSettings settings,
    DateTime month,
    int length,
  ) {
    HijriDate at(int day) {
      final date = DateTime(month.year, month.month, day);
      final shift = ref.read(hijriShiftProvider);
      return hijriDateOf(date, adjustment: shift(date));
    }

    String label(String month, int year) =>
        l10n.hijriMonthYear(month, settings.number(year));
    final first = at(1);
    final last = at(length);
    final firstName = l10n.hijriMonthName(first.month);
    final lastName = l10n.hijriMonthName(last.month);
    if (first.year != last.year) {
      return '${label(firstName, first.year)} – '
          '${label(lastName, last.year)}';
    }
    return label(
      first.month == last.month ? firstName : '$firstName – $lastName',
      first.year,
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.date,
    required this.read,
    required this.completed,
    required this.isToday,
    required this.settings,
  });

  final DateTime date;
  final bool read;
  final Set<WirdKind> completed;
  final bool isToday;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final label = l10n.date(date, settings);
    final kinds = [
      for (final kind in WirdKind.values)
        if (completed.contains(kind)) kind,
    ];
    return Semantics(
      container: true,
      label: [
        if (read) l10n.dayRead(label) else label,
        for (final kind in kinds) l10n.wirdDone(l10n.wirdName(kind)),
      ].join('، '),
      excludeSemantics: true,
      child: SizedBox(
        height: 56,
        child: Column(
          children: [
            const SizedBox(height: 2),
            _DayDisc(
              read: read,
              isToday: isToday,
              size: 36,
              child: Text(
                settings.number(date.day),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  height: 1.2,
                  fontWeight: read || isToday ? FontWeight.w600 : null,
                  color: isToday ? colors.gold : null,
                ),
              ),
            ),
            const SizedBox(height: 5),
            SizedBox(
              height: 8,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final kind in kinds)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 0.75),
                        child: _WirdMark(kind, size: 7),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The disc behind a day: filled when something was read, outlined in gold
/// today.
class _DayDisc extends StatelessWidget {
  const _DayDisc({
    this.read = false,
    this.isToday = false,
    this.size = 16,
    this.child,
  });

  final bool read;
  final bool isToday;
  final double size;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: read ? colors.gold.withValues(alpha: 0.20) : null,
        border: isToday ? Border.all(color: colors.gold, width: 1.5) : null,
      ),
      child: child == null
          ? null
          : Padding(
              padding: const EdgeInsets.all(3),
              child: FittedBox(fit: BoxFit.scaleDown, child: child),
            ),
    );
  }
}

/// A small gold shape, a different one for each wird.
class _WirdMark extends StatelessWidget {
  const _WirdMark(this.kind, {required this.size});

  final WirdKind kind;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _MarkPainter(kind, context.colors.gold),
  );
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.kind, this.color);

  final WirdKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color;
    final w = size.width;
    final h = size.height;
    Path shape(List<Offset> points) => Path()..addPolygon(points, true);
    switch (kind) {
      case WirdKind.morning:
        canvas.drawCircle(size.center(Offset.zero), w / 2, fill);
      case WirdKind.evening:
        canvas.drawPath(
          shape([
            Offset(w / 2, 0),
            Offset(w, h / 2),
            Offset(w / 2, h),
            Offset(0, h / 2),
          ]),
          fill,
        );
      case WirdKind.sleep:
        canvas.drawRect((Offset.zero & size).deflate(w * 0.08), fill);
      case WirdKind.waking:
        canvas.drawPath(
          shape([Offset(w / 2, 0), Offset(w, h), Offset(0, h)]),
          fill,
        );
      case WirdKind.afterPrayer:
        canvas.drawCircle(
          size.center(Offset.zero),
          w / 2 - w * 0.1,
          fill
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 0.2,
        );
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.kind != kind || old.color != color;
}

class _Legend extends StatelessWidget {
  const _Legend(this.items);

  final List<(Widget, String)> items;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: AppSpacing.unit * 2,
      runSpacing: AppSpacing.unit,
      children: [
        for (final (mark, label) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(child: mark),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// The wirds finished on each of the last seven days, as thin bars. It only
/// counts what was done: no streak and nothing about what was not.
class _LastWeek extends StatelessWidget {
  const _LastWeek({
    required this.today,
    required this.completed,
    required this.wirds,
    required this.settings,
  });

  final DateTime today;
  final Map<String, Set<WirdKind>> completed;

  /// How many wirds there are: a full bar.
  final int wirds;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final days = [
      for (var back = 6; back >= 0; back--)
        DateTime(today.year, today.month, today.day - back),
    ];
    final counts = [
      for (final day in days) completed[dayKey(day)]?.length ?? 0,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l10n.lastSevenDays),
        const SizedBox(height: 4),
        AppCard(
          padding: const EdgeInsetsDirectional.fromSTEB(10, 16, 10, 12),
          child: counts.every((count) => count == 0)
              ? Text(
                  l10n.weekEmpty,
                  textAlign: TextAlign.center,
                  style: theme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final (i, day) in days.indexed)
                          Expanded(
                            child: _Bar(
                              key: ValueKey('bar-${dayKey(day)}'),
                              label: l10n.weekDayCount(
                                l10n.date(day, settings, format: 'EEEE d MMMM'),
                                settings.number(counts[i]),
                              ),
                              letter: l10n.date(day, settings, format: 'ccccc'),
                              count: counts[i] == 0
                                  ? null
                                  : settings.number(counts[i]),
                              share: wirds == 0
                                  ? 0
                                  : (counts[i] / wirds).clamp(0, 1),
                              isToday: i == days.length - 1,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.unit),
                    Text(
                      l10n.weekCaption,
                      textAlign: TextAlign.center,
                      style: theme.bodySmall,
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.label,
    required this.letter,
    required this.count,
    required this.share,
    required this.isToday,
    super.key,
  });

  static const _height = 56.0;
  static const _width = 6.0;

  /// What a screen reader says for this day.
  final String label;
  final String letter;

  /// Written above the bar. Null when nothing was finished.
  final String? count;
  final double share;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    Widget fitted(String text, TextStyle? style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, style: style),
    );
    return Semantics(
      container: true,
      label: label,
      excludeSemantics: true,
      child: Column(
        children: [
          fitted(count ?? ' ', theme.labelMedium),
          const SizedBox(height: 4),
          SizedBox(
            height: _height,
            width: _width,
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                // The track, so that an empty day is still a day.
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.border.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(_width / 2),
                  ),
                  child: const SizedBox.expand(),
                ),
                if (share > 0)
                  FractionallySizedBox(
                    heightFactor: share,
                    widthFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.gold,
                        borderRadius: BorderRadius.circular(_width / 2),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          fitted(
            letter,
            theme.labelMedium?.copyWith(
              color: isToday ? colors.gold : colors.textSecondary,
              fontWeight: isToday ? FontWeight.w600 : null,
              decoration: isToday ? TextDecoration.underline : null,
              decorationColor: colors.gold,
            ),
          ),
        ],
      ),
    );
  }
}

/// The numbers of the shown month, side by side while they fit.
class _Summary extends StatelessWidget {
  const _Summary(this.items);

  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final tiles = [
      for (final (value, label) in items)
        MergeSemantics(
          child: AppCard(
            child: Column(
              children: [
                Text(
                  value,
                  style: theme.displaySmall?.copyWith(color: colors.gold),
                ),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: theme.bodySmall,
                ),
              ],
            ),
          ),
        ),
    ];
    if (MediaQuery.textScalerOf(context).scale(14) / 14 > 1.3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, tile) in tiles.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpacing.unit * 2),
            tile,
          ],
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, tile) in tiles.indexed) ...[
            if (i > 0) const SizedBox(width: AppSpacing.unit * 2),
            Expanded(child: tile),
          ],
        ],
      ),
    );
  }
}
