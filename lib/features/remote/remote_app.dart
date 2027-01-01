/// What the owner tells the app (GET /v1/app, server/src/app.ts): messages,
/// switches, the Hijri correction and the newest version. Read strictly: what
/// is unknown or too long is left out. Pure, so that it can be tested.
library;

import 'dart:convert';

import 'package:adhkari/core/hijri.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/settings.dart';

enum RemoteKind { news, update, season }

/// Features that depend on others and can be stopped without an update.
enum RemoteFeature { recitations, library, adhan, submissions }

/// The screens a message may open, as the server names them.
enum RemoteScreen {
  home,
  adhkar,
  saved,
  memorize,
  prayer,
  qibla,
  tasbih,
  myWird,
  reminders,
  settings,
  progress,
  onlineLibrary,
}

/// The one thing a message may offer to do. Never a web address.
sealed class RemoteAction {
  const RemoteAction();

  /// `screen:qibla`, `item:<id>` or `store:`; null for anything else.
  static RemoteAction? parse(String text) {
    final colon = text.indexOf(':');
    if (colon < 0) return null;
    final value = text.substring(colon + 1);
    return switch (text.substring(0, colon)) {
      'screen' => switch (RemoteScreen.values.asNameMap()[value]) {
        final screen? => OpenScreen(screen),
        null => null,
      },
      'item' => isLibraryId(value) ? OpenItem(value) : null,
      'store' => value.isEmpty ? const OpenStore() : null,
      _ => null,
    };
  }

  String encode();
}

class OpenScreen extends RemoteAction {
  const OpenScreen(this.screen);

  final RemoteScreen screen;

  @override
  String encode() => 'screen:${screen.name}';
}

class OpenItem extends RemoteAction {
  const OpenItem(this.id);

  final String id;

  @override
  String encode() => 'item:$id';
}

class OpenStore extends RemoteAction {
  const OpenStore();

  @override
  String encode() => 'store:';
}

class RemoteMessage {
  const RemoteMessage({
    required this.id,
    required this.kind,
    required this.titleAr,
    required this.bodyAr,
    required this.platform,
    required this.startsAt,
    required this.endsAt,
    this.titleEn,
    this.bodyEn,
    this.minVersion,
    this.maxVersion,
    this.belowVersion,
    this.notify = false,
    this.push = false,
    this.pushTo,
    this.action,
    this.source = '',
  });

  final String id;
  final RemoteKind kind;
  final String titleAr;
  final String bodyAr;
  final String? titleEn;
  final String? bodyEn;

  /// "all", "android" or "ios".
  final String platform;
  final String? minVersion;
  final String? maxVersion;

  /// For versions lower than this one only.
  final String? belowVersion;
  final DateTime startsAt;
  final DateTime endsAt;

  /// May also be a notification, not only a card.
  final bool notify;

  /// The server sends it as a push, so a phone that gets those must not notify
  /// of it again.
  final bool push;

  /// With [belowVersion]: the only ones the push goes to, as "android-2.0.0".
  /// Null for all that the message is for.
  final Set<String>? pushTo;
  final RemoteAction? action;

  /// Where religious words come from.
  final String source;

  /// Whether the words are shown in English; without them everybody reads the
  /// Arabic.
  bool english(String language) => language == 'en' && titleEn != null;
  String title(String language) => english(language) ? titleEn! : titleAr;
  String body(String language) => english(language) ? bodyEn! : bodyAr;

  bool appliesTo({
    required String platform,
    required String version,
    required DateTime now,
  }) =>
      !now.isBefore(startsAt) &&
      now.isBefore(endsAt) &&
      fits(platform: platform, version: version);

  /// Whether it is meant for this phone, whenever it runs.
  bool fits({required String platform, required String version}) =>
      (this.platform == 'all' || this.platform == platform) &&
      (minVersion == null || compareVersions(version, minVersion!) >= 0) &&
      (maxVersion == null || compareVersions(version, maxVersion!) <= 0) &&
      (belowVersion == null || compareVersions(version, belowVersion!) < 0);
}

class RemoteSwitch {
  const RemoteSwitch({this.on = true, this.reasonAr = '', this.reasonEn = ''});

  /// The way the app ships: everything on.
  static const shipped = RemoteSwitch();

  final bool on;
  final String reasonAr;
  final String reasonEn;

  String reason(String language) =>
      language == 'en' && reasonEn.isNotEmpty ? reasonEn : reasonAr;
}

/// The sighting of the moon in one country, for one Hijri month.
class RemoteCorrection {
  const RemoteCorrection({
    required this.country,
    required this.year,
    required this.month,
    required this.days,
  });

  /// ISO 3166 alpha-3, as the city list has it.
  final String country;
  final int year;
  final int month;
  final int days;
}

/// The days to add for [date] in [country]: a correction counts when the
/// calculated date, or the corrected one, falls in its month.
int remoteHijriDays(
  List<RemoteCorrection> corrections,
  String? country,
  DateTime date,
) {
  if (country == null) return 0;
  final plain = hijriDateOf(date);
  for (final c in corrections) {
    if (c.country != country) continue;
    bool inMonth(HijriDate d) => d.year == c.year && d.month == c.month;
    if (inMonth(plain) || inMonth(hijriDateOf(date, adjustment: c.days))) {
      return c.days;
    }
  }
  return 0;
}

/// The correction of the Hijri date in force for a calendar date, in days.
typedef HijriShift = int Function(DateTime date);

/// The user's own correction always wins; else that of the country of the
/// chosen city.
HijriShift hijriShift(
  AppSettings settings,
  List<RemoteCorrection> corrections,
) =>
    (date) => settings.hijriChosen
    ? settings.hijriAdjustment
    : remoteHijriDays(corrections, settings.prayer?.city.country, date);

/// What of an answer changes what is already planned on the phone.
String scheduleMark(RemoteApp app) => [
  for (final c in app.hijri) '${c.country}:${c.year}/${c.month}:${c.days}',
  if (app.switches[RemoteFeature.adhan]?.on == false) 'noAdhan',
].join(',');

class RemoteApp {
  const RemoteApp({
    this.messages = const [],
    this.switches = const {},
    this.hijri = const [],
    this.latest = const {},
    this.reciters = const {},
    this.past,
    this.pastCut,
  });

  /// The messages that ended lately and were not withdrawn; null from a server
  /// that does not name them.
  final List<RemoteMessage>? past;

  /// Set when [past] was too long to be whole: it holds every message that ends
  /// after this.
  final DateTime? pastCut;

  /// The address of the picture of a reciter, by the id of mp3quran.net.
  final Map<int, String> reciters;

  final List<RemoteMessage> messages;
  final Map<RemoteFeature, RemoteSwitch> switches;
  final List<RemoteCorrection> hijri;

  /// The newest version by "android" and "ios".
  final Map<String, String> latest;
}

const remoteMaxJson = 64 * 1024;
const _maxTitle = 60;
const _maxBody = 300;
const _maxReason = 120;
const _maxSource = 300;
const _maxPast = 30;

final _version = RegExp(r'^\d{1,3}\.\d{1,3}\.\d{1,3}$');
// Control characters but the line break.
final _control = RegExp(r'[\x00-\x09\x0B-\x1F\x7F]');

/// Both must be versions of three numbers.
int compareVersions(String a, String b) {
  final x = a.split('.').map(int.parse).toList();
  final y = b.split('.').map(int.parse).toList();
  for (var i = 0; i < 3; i++) {
    if (x[i] != y[i]) return x[i] - y[i];
  }
  return 0;
}

String? _words(Object? value, int max) =>
    value is String &&
        value.trim().isNotEmpty &&
        value.length <= max &&
        !_control.hasMatch(value)
    ? value.trim()
    : null;

/// Null when the field is there and is no version.
({String? value})? _versionOf(Object? value) => switch (value) {
  null => (value: null),
  final String v when _version.hasMatch(v) => (value: v),
  _ => null,
};

RemoteMessage? _message(Object? json) {
  if (json is! Map) return null;
  final id = json['id'];
  final kind = RemoteKind.values.asNameMap()[json['kind']];
  final title = json['title'];
  final body = json['body'];
  final platform = json['platform'];
  if (id is! String || !isLibraryId(id) || kind == null) return null;
  if (title is! Map || body is! Map) return null;
  if (platform != 'all' && platform != 'android' && platform != 'ios') {
    return null;
  }
  final titleAr = _words(title['ar'], _maxTitle);
  final bodyAr = _words(body['ar'], _maxBody);
  final starts = DateTime.tryParse('${json['startsAt']}');
  final ends = DateTime.tryParse('${json['endsAt']}');
  final min = _versionOf(json['minVersion']);
  final max = _versionOf(json['maxVersion']);
  final below = _versionOf(json['belowVersion']);
  if (titleAr == null || bodyAr == null || starts == null || ends == null) {
    return null;
  }
  // A bound that cannot be read could let the wrong phones in.
  if (min == null || max == null || below == null) return null;
  final titleEn = _words(title['en'], _maxTitle);
  final bodyEn = _words(body['en'], _maxBody);
  final both = titleEn != null && bodyEn != null;
  final action = json['action'];
  final source = _words(json['source'], _maxSource);
  // Religious words are never shown without their whole source.
  if (json.containsKey('source') && source == null) return null;
  return RemoteMessage(
    id: id,
    kind: kind,
    titleAr: titleAr,
    bodyAr: bodyAr,
    titleEn: both ? titleEn : null,
    bodyEn: both ? bodyEn : null,
    platform: platform as String,
    minVersion: min.value,
    maxVersion: max.value,
    belowVersion: below.value,
    startsAt: starts,
    endsAt: ends,
    notify: json['notify'] == true,
    push: json['push'] == true,
    pushTo: switch (json['pushTo']) {
      final List<Object?> list => list.whereType<String>().toSet(),
      _ => null,
    },
    action: action is Map
        ? RemoteAction.parse('${action['type']}:${action['value'] ?? ''}')
        : null,
    source: source ?? '',
  );
}

RemoteCorrection? _correction(Object? json) => switch (json) {
  {
    'country': final String country,
    'year': final int year,
    'month': final int month,
    'days': final int days,
  }
      when country.length == 3 &&
          month >= 1 &&
          month <= 12 &&
          days.abs() <= 2 =>
    RemoteCorrection(country: country, year: year, month: month, days: days),
  _ => null,
};

/// Null when the answer is not what this app understands.
RemoteApp? parseRemoteApp(String json) {
  if (json.length > remoteMaxJson) return null;
  final Object? data;
  try {
    data = jsonDecode(json);
  } on FormatException {
    return null;
  }
  if (data is! Map || data['schema'] != 1) return null;
  final messages = data['messages'];
  final switches = data['switches'];
  final hijri = data['hijri'];
  final latest = data['latest'];
  final reciters = data['reciters'];
  final past = data['past'];
  return RemoteApp(
    past: past is List
        ? [for (final m in past.take(_maxPast)) ?_message(m)]
        : null,
    pastCut: DateTime.tryParse('${data['pastCut']}'),
    reciters: {
      if (reciters is Map)
        for (final MapEntry(:key, :value) in reciters.entries.take(100))
          if (int.tryParse('$key') case final id?)
            if (value is String && value.length <= _maxSource) id: value,
    },
    messages: [
      if (messages is List)
        for (final m in messages.take(20)) ?_message(m),
    ],
    switches: {
      if (switches is Map)
        for (final feature in RemoteFeature.values)
          if (switches[feature.name] case final Map<Object?, Object?> s
              when s['on'] is bool)
            feature: RemoteSwitch(
              on: s['on'] as bool,
              reasonAr: switch (s['reason']) {
                {'ar': final Object? ar} => _words(ar, _maxReason) ?? '',
                _ => '',
              },
              reasonEn: switch (s['reason']) {
                {'en': final Object? en} => _words(en, _maxReason) ?? '',
                _ => '',
              },
            ),
    },
    hijri: [
      if (hijri is List)
        for (final c in hijri.take(60)) ?_correction(c),
    ],
    latest: {
      if (latest is Map)
        for (final platform in ['android', 'ios'])
          if (latest[platform] case final String v when _version.hasMatch(v))
            platform: v,
    },
  );
}

/// The message the home screen shows: the newest that fits this phone and was
/// not closed.
RemoteMessage? cardMessage(
  RemoteApp app, {
  required String platform,
  required String version,
  required DateTime now,
  required Set<String> handled,
}) {
  RemoteMessage? found;
  for (final m in app.messages) {
    if (handled.contains(m.id) ||
        !m.appliesTo(platform: platform, version: version, now: now)) {
      continue;
    }
    if (found == null || m.startsAt.isAfter(found.startsAt)) found = m;
  }
  return found;
}

/// How a closed update card is remembered.
String updateHandledId(String version) => 'update-$version';

/// The newer version to tell of quietly, unless a message of the owner already
/// does.
String? newerVersion(
  RemoteApp app, {
  required String platform,
  required String version,
  required DateTime now,
  required Set<String> handled,
}) {
  final latest = app.latest[platform];
  if (latest == null || compareVersions(latest, version) <= 0) return null;
  if (handled.contains(updateHandledId(latest))) return null;
  final told = app.messages.any(
    (m) =>
        m.kind == RemoteKind.update &&
        m.action is OpenStore &&
        m.appliesTo(platform: platform, version: version, now: now),
  );
  return told ? null : latest;
}

/// A notification for a message that is older than this is no news.
const remoteNewsAge = Duration(days: 2);

/// The message this phone notifies of by itself, when no push does: only with
/// [pushed] is a message that the server pushes left to the push.
RemoteMessage? messageToNotify(
  RemoteApp app, {
  required String platform,
  required String version,
  required DateTime now,
  required Set<String> done,
  required bool pushed,
}) {
  final left = RemoteApp(
    messages: [
      for (final m in app.messages)
        if (m.notify &&
            !(pushed &&
                m.push &&
                (m.pushTo?.contains('$platform-$version') ?? true)) &&
            now.difference(m.startsAt) < remoteNewsAge)
          m,
    ],
  );
  return cardMessage(
    left,
    platform: platform,
    version: version,
    now: now,
    handled: done,
  );
}
