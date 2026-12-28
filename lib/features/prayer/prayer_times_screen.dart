import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Whether the clock in [city] shows another time than the phone.
bool isOtherTimeZone(City city, DateTime now) {
  if (city.timeZone.isEmpty) return false;
  if (tz.timeZoneDatabase.locations.length < 2) tz_data.initializeTimeZones();
  final location = tz.timeZoneDatabase.locations[city.timeZone];
  if (location == null) return false;
  return tz.TZDateTime.from(now, location).timeZoneOffset != now.timeZoneOffset;
}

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
    return ListView(
      padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
      children: [
        Text(l10n.prayerIntro, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: AppSpacing.unit * 3),
        FilledButton(
          onPressed: () => context.push(AppRoutes.cities),
          child: Text(l10n.chooseCity),
        ),
      ],
    );
  }
}

class _Times extends ConsumerWidget {
  const _Times(this.prayer);

  final PrayerSettings prayer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final now = ref.watch(nowProvider);
    final (_, nextAt) = prayer.nextAfter(now);
    void change(PrayerSettings Function(PrayerSettings) edit) => ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(prayer: edit(s.prayer!)));

    return ListView(
      padding: const EdgeInsetsDirectional.only(bottom: AppSpacing.unit * 4),
      children: [
        ListTile(
          leading: const Icon(Icons.location_city),
          title: Text(l10n.cityName(prayer.city)),
          subtitle: Text(l10n.date(now, settings, format: 'EEEE d MMMM')),
          trailing: IconButton(
            onPressed: () => context.push(AppRoutes.cities),
            tooltip: l10n.changeCity,
            icon: const Icon(Icons.edit_outlined),
          ),
        ),
        if (isOtherTimeZone(prayer.city, now)) _Note(l10n.otherTimeZone),
        for (final MapEntry(key: time, value: at)
            in prayer.timesOn(now).entries)
          ListTile(
            title: Text(
              l10n.prayerName(time),
              style: at == nextAt
                  ? const TextStyle(fontWeight: FontWeight.w600)
                  : null,
            ),
            subtitle: at == nextAt ? Text(l10n.nextLabel) : null,
            trailing: Text(
              l10n.timeOf(at, settings),
              style: theme.textTheme.titleMedium?.copyWith(
                color: at == nextAt ? theme.colorScheme.primary : null,
                fontWeight: at == nextAt ? FontWeight.w600 : null,
              ),
            ),
          ),
        _Note(l10n.prayerTimesNote),
        const Divider(),
        ListTile(
          title: Text(l10n.calculationMethod),
          subtitle: Text(l10n.methodName(prayer.method.name)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            final picked = await showDialog<PrayerMethod>(
              context: context,
              builder: (_) => _MethodDialog(prayer.method),
            );
            if (picked != null) change((p) => p.copyWith(method: picked));
          },
        ),
        if (prayer.method == PrayerMethod.ummAlQura) _Note(l10n.ummAlQuraNote),
        SwitchListTile(
          title: Text(l10n.hanafiAsr),
          subtitle: Text(l10n.hanafiAsrNote),
          value: prayer.hanafi,
          onChanged: (on) => change((p) => p.copyWith(hanafi: on)),
        ),
        ExpansionTile(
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
        ListTile(
          title: Text(l10n.reminders),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(AppRoutes.reminders),
        ),
        ListTile(
          title: Text(l10n.removeCity),
          onTap: () => ref
              .read(settingsProvider.notifier)
              .change((s) => s.withoutCity()),
        ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.symmetric(
      horizontal: AppSpacing.screenMargin,
      vertical: AppSpacing.unit,
    ),
    child: Text(
      text,
      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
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
            trailing: method == current ? const Icon(Icons.check) : null,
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
    return ListTile(
      title: Text(name),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            onPressed: minutes > -PrayerSettings.maxAdjustment
                ? () => onChanged(minutes - 1)
                : null,
            tooltip: l10n.minuteLess(name),
            icon: const Icon(Icons.remove),
          ),
          Text(l10n.minutesShift(value)),
          IconButton(
            onPressed: minutes < PrayerSettings.maxAdjustment
                ? () => onChanged(minutes + 1)
                : null,
            tooltip: l10n.minuteMore(name),
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}
