/// The rules of listening to the Quran from mp3quran.net: the readings, the
/// times of their verses, the order of "repeat after the reciter" and the
/// addresses that may be asked. Pure, no UI and no network.
///
/// tool/import_mp3quran.dart writes the list of readings. No audio is part of
/// the app.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:adhkari/core/arabic_text.dart';
import 'package:flutter/foundation.dart' show immutable;

const recitationCatalogAsset = 'content/raw/mp3quran/readings.json';

/// The only hosts that listening talks to.
const recitationHosts = {'www.mp3quran.net', 'cdn.mp3quran.net'};

/// Whether [url] may be asked: https to one of [recitationHosts], nothing else.
/// Every redirect is checked with it too.
bool isRecitationUrl(Uri url) =>
    url.scheme == 'https' &&
    recitationHosts.contains(url.host) &&
    url.port == 443 &&
    url.userInfo.isEmpty;

/// The readings offered first, by their id: well-known reciters whose verses
/// are timed, those the app has a picture of before the others.
const curatedReadings = [
  112, // al-Minshawi
  53, // Abdul Basit
  123, // al-Afasy
  92, // Yasser Al-Dosari
  54, // al-Sudais
  31, // al-Shuraim
  102, // al-Muaiqly
  30, // al-Ghamdi
  62, // al-Juhany
  86, // al-Qatami
  125, // Mustafa Ismail
  121, // al-Banna
  217, // Baleela
  118, // al-Husary
  5, // Ahmad Al-Ajmy
  109, // Muhammad Ayyub
];

/// The reading of a new user.
const defaultReading = 118;

/// One reading of the whole Quran, or of a part of it, by one reciter. All are
/// Hafs from Asim, like the text of the app.
@immutable
class Reading {
  const Reading({
    required this.id,
    required this.reciter,
    required this.arabic,
    required this.english,
    required this.styleArabic,
    required this.styleEnglish,
    required this.server,
    this.timingRead,
    this.surahs,
  });

  final int id;
  final int reciter;

  /// The name of the reciter, as mp3quran.net has it.
  final String arabic;
  final String english;

  /// Murattal, mujawwad and so on.
  final String styleArabic;
  final String styleEnglish;

  /// The folder of the files, with its slash.
  final String server;

  /// The id the times of the verses are asked with, or null without them.
  final int? timingRead;

  /// The surahs there are, in order. Null for all of them.
  final List<int>? surahs;

  bool get timed => timingRead != null;

  String name(String language) => language == 'en' ? english : arabic;
  String style(String language) =>
      language == 'en' ? styleEnglish : styleArabic;

  bool has(int surah) =>
      surah >= 1 && surah <= 114 && (surahs?.contains(surah) ?? true);

  List<int> get all => surahs ?? List.generate(114, (i) => i + 1);

  /// The next surah there is after [surah], or null.
  int? after(int surah) => all.where((n) => n > surah).firstOrNull;
  int? before(int surah) => all.where((n) => n < surah).lastOrNull;

  static String fileName(int surah) => '${'$surah'.padLeft(3, '0')}.mp3';

  Uri audioUrl(int surah) => Uri.parse('$server${fileName(surah)}');

  /// Only for a [timed] reading.
  Uri timingUrl(int surah) => Uri.https(
    'www.mp3quran.net',
    '/api/v3/ayat_timing',
    {'surah': '$surah', 'read': '$timingRead'},
  );
}

class ReadingCatalog {
  ReadingCatalog(this.readings) : _byId = {for (final r in readings) r.id: r};

  /// A damaged entry, or one outside the allowed hosts, is left out.
  factory ReadingCatalog.parse(String json) {
    final data = jsonDecode(json) as Map<String, dynamic>;
    final readings = <Reading>[];
    for (final item in data['readings'] as List) {
      if (item case {
        'id': final int id,
        'reciter': final int reciter,
        'ar': final String arabic,
        'en': final String english,
        'styleAr': final String styleArabic,
        'styleEn': final String styleEnglish,
        'server': final String server,
      }) {
        final url = Uri.tryParse(server);
        if (url == null || !isRecitationUrl(url) || !server.endsWith('/')) {
          continue;
        }
        final surahs = item['surahs'];
        readings.add(
          Reading(
            id: id,
            reciter: reciter,
            arabic: arabic,
            english: english,
            styleArabic: styleArabic,
            styleEnglish: styleEnglish,
            server: server,
            timingRead: item['read'] as int?,
            surahs: surahs is List ? surahs.cast<int>() : null,
          ),
        );
      }
    }
    return ReadingCatalog(readings);
  }

  final List<Reading> readings;
  final Map<int, Reading> _byId;

  Reading? byId(int? id) => _byId[id];

  Reading get fallback => byId(defaultReading) ?? readings.first;

  List<Reading> get curated => [for (final id in curatedReadings) ?byId(id)];

  /// What matches [query], each reading once: the starred ones first, then the
  /// well-known ones, then the rest by name.
  ({List<Reading> starred, List<Reading> known, List<Reading> others}) ordered(
    String query,
    String language,
    Set<int> starred,
  ) {
    final found = search(query, language);
    final matching = found.toSet();
    final known = [
      for (final r in curated)
        if (matching.contains(r)) r,
    ];
    return (
      starred: [
        for (final r in [...known, ...found.where((r) => !known.contains(r))])
          if (starred.contains(r.id)) r,
      ],
      known: [
        for (final r in known)
          if (!starred.contains(r.id)) r,
      ],
      others: [
        for (final r in found)
          if (!starred.contains(r.id) && !known.contains(r)) r,
      ],
    );
  }

  /// The readings that match [query] by name or style, in either language, by
  /// name.
  List<Reading> search(String query, String language) {
    final wanted = normalizeForSearch(query);
    bool matches(String text) => normalizeForSearch(text).contains(wanted);
    final found = [
      for (final r in readings)
        if (wanted.isEmpty ||
            matches('${r.arabic} ${r.styleArabic}') ||
            matches('${r.english} ${r.styleEnglish}'))
          r,
    ];
    return found..sort((a, b) => a.name(language).compareTo(b.name(language)));
  }
}

/// Where each verse of one surah is in its file.
class VerseTimings {
  const VerseTimings._(this._starts, this._ends);

  /// Null unless the answer holds the verses 1 to [verses], each once and in
  /// order: a reading counted another way is played without following.
  /// Verse 0 of the answer, what is recited before verse 1, is not a verse.
  static VerseTimings? parse(String json, {required int verses}) {
    final Object? data;
    try {
      data = jsonDecode(json);
    } on FormatException {
      return null;
    }
    if (data is! List) return null;
    final starts = <int>[];
    final ends = <int>[];
    for (final item in data) {
      if (item case {
        'ayah': final int verse,
        'start_time': final int start,
        'end_time': final int end,
      }) {
        if (verse == 0) continue;
        if (verse != starts.length + 1 || start < 0 || end <= start) {
          return null;
        }
        if (starts.isNotEmpty && start < starts.last) return null;
        starts.add(start);
        ends.add(end);
      } else {
        return null;
      }
    }
    return starts.length == verses ? VerseTimings._(starts, ends) : null;
  }

  final List<int> _starts;
  final List<int> _ends;

  int get count => _starts.length;

  Duration startOf(int verse) => Duration(milliseconds: _starts[verse - 1]);
  Duration endOf(int verse) => Duration(milliseconds: _ends[verse - 1]);

  /// The verse at [position], the last one that has begun, or null before the
  /// first.
  int? verseAt(Duration position) {
    final ms = position.inMilliseconds;
    var low = 0;
    var high = _starts.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (_starts[middle] <= ms) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low == 0 ? null : low;
  }

  /// Whether the times can belong to a file this long. Some readings have
  /// times of another recording than the one that is served.
  bool fits(Duration file) {
    final last = _ends.last;
    final length = file.inMilliseconds;
    return last <= length + 3000 &&
        length - last <= math.max(20000, length ~/ 20);
  }
}

/// "Repeat after me": the verses [from] to [to], each [verseTimes] times, all
/// of it [rangeTimes] times. With [pause], every time is followed by as long a
/// silence, for the listener to repeat.
@immutable
class RepeatPlan {
  const RepeatPlan({
    required this.from,
    required this.to,
    this.verseTimes = 3,
    this.rangeTimes = 1,
    this.pause = false,
  }) : assert(from <= to),
       assert(verseTimes > 0 && rangeTimes > 0);

  static const maxTimes = 20;

  final int from;
  final int to;
  final int verseTimes;
  final int rangeTimes;

  /// A silence after every time, only for who asks for it.
  final bool pause;

  RepeatStep get first => RepeatStep(from);

  /// What follows [step], or null when all is done.
  RepeatStep? after(RepeatStep step) {
    if (pause && !step.silent) {
      return RepeatStep(
        step.verse,
        time: step.time,
        round: step.round,
        silent: true,
      );
    }
    if (step.time < verseTimes) {
      return RepeatStep(step.verse, time: step.time + 1, round: step.round);
    }
    if (step.verse < to) {
      return RepeatStep(step.verse + 1, round: step.round);
    }
    if (step.round < rangeTimes) return RepeatStep(from, round: step.round + 1);
    return null;
  }
}

@immutable
class RepeatStep {
  const RepeatStep(
    this.verse, {
    this.time = 1,
    this.round = 1,
    this.silent = false,
  });

  final int verse;

  /// Which time of the verse, and of the range, from 1.
  final int time;
  final int round;

  /// The listener's turn: the verse runs again without sound, which lasts
  /// exactly as long as it does and keeps the phone from putting the app to
  /// sleep.
  final bool silent;

  @override
  bool operator ==(Object other) =>
      other is RepeatStep &&
      other.verse == verse &&
      other.time == time &&
      other.round == round &&
      other.silent == silent;

  @override
  int get hashCode => Object.hash(verse, time, round, silent);

  @override
  String toString() => '$verse x$time/$round${silent ? ' silent' : ''}';
}

/// The length of what plays: what the player says, or when it cannot tell, as
/// with some streams, the end of the last verse. Null when neither is known.
Duration? recitationLength(Duration? reported, VerseTimings? timings) =>
    reported != null && reported > Duration.zero
    ? reported
    : timings?.endOf(timings.count);

/// Where a drag of the bar to [to] leads, and the verse there. While verses are
/// repeated it leads to the start of one of them.
({Duration at, int? verse}) seekTarget(
  Duration to, {
  Duration? length,
  VerseTimings? timings,
  RepeatPlan? plan,
}) {
  var at = to < Duration.zero ? Duration.zero : to;
  if (length != null && at > length) at = length;
  if (timings == null) return (at: at, verse: null);
  final verse = timings.verseAt(at);
  if (plan == null) return (at: at, verse: verse);
  final kept = (verse ?? plan.from).clamp(plan.from, plan.to);
  return (at: timings.startOf(kept), verse: kept);
}

/// Where a surah of a reading stands on the phone.
enum SurahDownload { none, queued, downloading, partial, done }

SurahDownload surahDownload({
  required bool file,
  required bool part,
  required bool queued,
  required bool current,
}) {
  // A finished file wins: what is half there is never taken for it.
  if (file) return SurahDownload.done;
  if (current) return SurahDownload.downloading;
  if (queued) return SurahDownload.queued;
  return part ? SurahDownload.partial : SurahDownload.none;
}

/// Megabytes with Western digits, with one decimal under ten.
String megabytes(int bytes) {
  final mb = bytes / (1024 * 1024);
  return mb < 10 ? mb.toStringAsFixed(1) : '${mb.round()}';
}
