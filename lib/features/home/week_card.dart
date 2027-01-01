import 'dart:math';

import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/progress/progress_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The seven days of this week, from Saturday: the upper half of a circle is
/// the morning wird, the lower half the evening one, from what "your days"
/// counts. It only shows what was read.
class WeekCard extends ConsumerWidget {
  const WeekCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final settings = ref.watch(settingsProvider);
    final completed =
        ref.watch(completedWirdsProvider).value ??
        const <String, Set<WirdKind>>{};
    final today = parseDayKey(ref.watch(todayProvider));
    final back = (today.weekday + 1) % 7;

    Widget day(int i) {
      // Calendar arithmetic, not Duration: a day can last 23 or 25 hours.
      final date = DateTime(today.year, today.month, today.day - back + i);
      final done = completed[dayKey(date)] ?? const <WirdKind>{};
      final morning = done.contains(WirdKind.morning);
      final evening = done.contains(WirdKind.evening);
      final name = l10n.date(date, settings, format: 'EEEE');
      String state(bool read) => read ? l10n.weekRead : l10n.weekNotRead;
      final isToday = i == back;
      return Semantics(
        key: ValueKey('week-${dayKey(date)}'),
        container: true,
        label: i > back
            ? l10n.weekDayAhead(name)
            : l10n.weekDayState(name, state(morning), state(evening)),
        excludeSemantics: true,
        child: Column(
          children: [
            CustomPaint(
              size: const Size.square(26),
              painter: _DayPainter(
                morning: morning,
                evening: evening,
                today: isToday,
                ahead: i > back,
                colors: colors,
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                l10n.date(date, settings, format: 'ccccc'),
                style: theme.labelMedium?.copyWith(
                  color: isToday ? colors.gold : colors.textSecondary,
                  fontWeight: isToday ? FontWeight.w600 : null,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.gap),
      child: AppCard(
        onTap: () => context.push(AppRoutes.progress),
        padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 10, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 6),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpacing.unit,
                children: [
                  Text(l10n.weekTitle, style: theme.titleSmall),
                  Text(l10n.weekHalves, style: theme.bodySmall),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [for (var i = 0; i < 7; i++) Expanded(child: day(i))],
            ),
          ],
        ),
      ),
    );
  }
}

/// A circle in two halves with a fine line between them. A half is filled when
/// its wird was read: told by the fill, not by a color alone.
class _DayPainter extends CustomPainter {
  const _DayPainter({
    required this.morning,
    required this.evening,
    required this.today,
    required this.ahead,
    required this.colors,
  });

  final bool morning;
  final bool evening;
  final bool today;
  final bool ahead;
  final AppColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(2);
    final fill = Paint()..color = colors.gold;
    if (morning) canvas.drawArc(rect, pi, pi, true, fill);
    if (evening) canvas.drawArc(rect, 0, pi, true, fill);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = ahead ? colors.border : colors.textMuted;
    canvas.drawOval(rect, line);
    if (!ahead) {
      // Between the halves, also when both are filled.
      canvas.drawLine(
        rect.centerLeft,
        rect.centerRight,
        Paint()
          ..strokeWidth = 1.5
          ..color = morning && evening ? colors.surface : line.color,
      );
    }
    if (today) {
      canvas.drawOval(
        (Offset.zero & size).inflate(1.5),
        line
          ..strokeWidth = 1.5
          ..color = colors.gold,
      );
    }
  }

  @override
  bool shouldRepaint(_DayPainter old) =>
      old.morning != morning ||
      old.evening != evening ||
      old.today != today ||
      old.ahead != ahead ||
      old.colors != colors;
}
