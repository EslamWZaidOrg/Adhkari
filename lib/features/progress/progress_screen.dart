import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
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
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final today = ref.watch(todayProvider);
    final days = ref.watch(readingDaysProvider).value ?? const <String>{};
    final now = parseDayKey(today);
    final month = DateTime(now.year, now.month + _offset);
    final length = DateTime(month.year, month.month + 1, 0).day;
    // The week starts on Saturday.
    final leading = (month.weekday + 1) % 7;
    final readThisMonth = days
        .where((d) => d.startsWith(dayKey(month).substring(0, 7)))
        .length;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.yourDays)),
      body: ListView(
        padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => setState(() => _offset--),
                tooltip: l10n.previousMonth,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  l10n.date(month, settings, format: 'MMMM y'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge,
                ),
              ),
              IconButton(
                onPressed: _offset < 0 ? () => setState(() => _offset++) : null,
                tooltip: l10n.nextMonth,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.unit * 2),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i < 7; i++)
                ExcludeSemantics(
                  child: Center(
                    child: FittedBox(
                      child: Text(
                        // 2000-01-01 was a Saturday.
                        l10n.date(
                          DateTime(2000, 1, 1 + i),
                          settings,
                          format: 'ccccc',
                        ),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              for (var i = 0; i < leading; i++) const SizedBox.shrink(),
              for (var d = 1; d <= length; d++)
                _Day(
                  date: DateTime(month.year, month.month, d),
                  read: days.contains(
                    dayKey(DateTime(month.year, month.month, d)),
                  ),
                  isToday:
                      dayKey(DateTime(month.year, month.month, d)) == today,
                  settings: settings,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.unit * 2),
          if (readThisMonth > 0)
            Text(
              l10n.daysThisMonth(settings.number(readThisMonth)),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          const SizedBox(height: AppSpacing.unit),
          Text(
            l10n.daysNote,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.date,
    required this.read,
    required this.isToday,
    required this.settings,
  });

  final DateTime date;
  final bool read;
  final bool isToday;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final label = l10n.date(date, settings);
    return Semantics(
      label: read ? l10n.dayRead(label) : label,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: read ? scheme.primary : null,
            border: isToday
                ? Border.all(color: scheme.onSurface, width: 1.5)
                : null,
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.unit / 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  settings.number(date.day),
                  style: TextStyle(
                    color: read ? scheme.onPrimary : scheme.onSurface,
                    fontWeight: read ? FontWeight.w600 : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
