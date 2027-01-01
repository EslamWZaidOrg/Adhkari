import 'dart:convert';

import 'package:adhkari/core/host.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/session/session_controller.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:home_widget/home_widget.dart';

const _provider = 'app.adhkari.android.WirdWidgetProvider';

/// The iPhone widget, in ios/WirdWidget, and the group it reads the data from.
const iosWidgetKind = 'WirdWidget';
const iosAppGroup = 'group.app.adhkari.ios';

/// How far ahead the widget is told the times of the prayers.
const widgetDays = 30;

/// What the widget needs to choose and draw the current wird by itself, since
/// the time of day changes while the app is closed.
Future<Map<String, dynamic>> widgetData({
  required AppDatabase db,
  required AppSettings settings,
  required ContentLibrary content,
  required DateTime now,
}) async {
  final l10n = lookupAppLocalizations(settings.language.locale);
  final day = settings.dayKeyAt(now);
  final sessions = await db.sessionsOn(day);
  return {
    'day': day,
    'morning_start': settings.bounds.morning,
    'evening_start': settings.bounds.evening,
    'sleep_start': settings.bounds.sleep,
    // The morning and evening of each coming day, when they follow the prayers.
    'days': {
      if (settings.prayer != null)
        for (var i = 0; i < widgetDays; i++)
          if (DateTime(now.year, now.month, now.day + i, 12) case final date)
            if (settings.boundsAt(date) case final bounds)
              dayKey(date): [bounds.morning, bounds.evening],
    },
    'eastern_digits': settings.usesEasternDigits,
    'start': l10n.start,
    'resume': l10n.resume,
    'size_text': l10n.wirdSize('%1'),
    'progress_text': l10n.wirdProgress('%1', '%2'),
    'wirds': {
      for (final kind in WirdKind.timed)
        if (content.has(kind))
          kind.category: {
            'name': l10n.wirdName(kind),
            'done_text': l10n.wirdDone(l10n.wirdName(kind)),
            'full_total': content.of(kind).length,
          },
    },
    'progress': {
      for (final kind in WirdKind.timed)
        if (content.has(kind))
          kind.category: _progress(
            WirdProgress.of(
              content,
              kind,
              sessions,
              await db.countsOf(day, kind),
            ),
          ),
    },
  };
}

Map<String, dynamic> _progress(WirdProgress p) => {
  'done': p.done,
  'total': p.total,
  'started': p.started,
  'completed': p.completed,
};

Future<void> syncHomeWidget({
  required AppDatabase db,
  required AppSettings settings,
  required ContentLibrary content,
  required DateTime now,
}) async {
  final data = await widgetData(
    db: db,
    settings: settings,
    content: content,
    now: now,
  );
  if (isIOS) await HomeWidget.setAppGroupId(iosAppGroup);
  await HomeWidget.saveWidgetData<String>('wird', jsonEncode(data));
  await HomeWidget.updateWidget(
    qualifiedAndroidName: _provider,
    iOSName: iosWidgetKind,
  );
}

/// "adhkari://session/morning" -> morning.
WirdKind? kindFromWidgetUri(Uri? uri) =>
    uri == null || uri.host != 'session' || uri.pathSegments.isEmpty
    ? null
    : WirdKind.fromCategory(uri.pathSegments.first);
