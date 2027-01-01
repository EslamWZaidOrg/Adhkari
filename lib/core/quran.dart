/// The Quran of the app: the text of Tanzil, verse by verse and unchanged, and
/// the divisions of the Madinah mushaf from Tanzil's metadata.
///
/// Pure Dart: tool/bundle_content.dart uses it too. The text is read from
/// content/raw/tanzil/, packed into [quranAsset] and loaded by
/// `quranProvider` (quran_providers.dart).
library;

const quranAsset = 'assets/content/quran.txt';

/// Every verse folded for search, one a line, made at build time.
const quranSearchAsset = 'assets/content/quran_search.txt';

const surahCount = 114;
const verseCount = 6236;

/// One verse, by its surah and number, both from 1. Ordered as in the mushaf.
class VerseRef implements Comparable<VerseRef> {
  const VerseRef(this.surah, this.ayah);

  final int surah;
  final int ayah;

  @override
  int compareTo(VerseRef other) =>
      surah != other.surah ? surah - other.surah : ayah - other.ayah;

  bool operator <(VerseRef other) => compareTo(other) < 0;
  bool operator <=(VerseRef other) => compareTo(other) <= 0;
  bool operator >(VerseRef other) => compareTo(other) > 0;
  bool operator >=(VerseRef other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) =>
      other is VerseRef && other.surah == surah && other.ayah == ayah;

  @override
  int get hashCode => Object.hash(surah, ayah);

  @override
  String toString() => '$surah:$ayah';
}

class Surah {
  const Surah({
    required this.number,
    required this.name,
    required this.verses,
    required this.start,
    this.bismillah,
    this.latinName,
    this.meaning,
    this.meccan,
  });

  final int number;

  /// In Arabic, as the source has it.
  final String name;

  /// The text of each verse, verbatim. Verse `n` is `verses[n - 1]`.
  final List<String> verses;

  /// The absolute index of the first verse.
  final int start;

  /// Shown above the surah and not part of its first verse. Null for
  /// al-Fatiha, where it is the first verse, and at-Tawbah, which has none.
  final String? bismillah;

  /// From the metadata, null without it.
  final String? latinName;
  final String? meaning;
  final bool? meccan;

  int get length => verses.length;

  VerseRef ref(int ayah) => VerseRef(number, ayah);
}

/// Verses [from] to [to] of one surah, shown as one paragraph.
class VerseRun {
  const VerseRun(this.surah, this.from, this.to);

  final int surah;
  final int from;
  final int to;

  @override
  bool operator ==(Object other) =>
      other is VerseRun &&
      other.surah == surah &&
      other.from == from &&
      other.to == to;

  @override
  int get hashCode => Object.hash(surah, from, to);

  @override
  String toString() => '$surah:$from-$to';
}

/// Where the parts of the Madinah mushaf begin. All numbers start at 1.
class QuranMeta {
  QuranMeta({
    required this.juzStarts,
    required this.quarterStarts,
    required this.pageStarts,
    required this.sajdas,
  });

  /// 30 juz, 240 quarters of a hizb and 604 pages, each by its first verse.
  final List<VerseRef> juzStarts;
  final List<VerseRef> quarterStarts;
  final List<VerseRef> pageStarts;

  /// The verses with a prostration of recitation.
  final Set<VerseRef> sajdas;

  int juzOf(VerseRef ref) => _partOf(juzStarts, ref);
  int quarterOf(VerseRef ref) => _partOf(quarterStarts, ref);
  int pageOf(VerseRef ref) => _partOf(pageStarts, ref);

  /// The last part that starts at or before [ref].
  static int _partOf(List<VerseRef> starts, VerseRef ref) {
    var low = 0;
    var high = starts.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (starts[middle] <= ref) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }
}

class QuranText {
  QuranText(this.surahs, {this.meta});

  final List<Surah> surahs;

  /// Null while Tanzil's metadata is not bundled: then there are no juz,
  /// hizb, page or sajda.
  final QuranMeta? meta;

  /// The number of verses.
  late final int length = surahs.fold(0, (sum, s) => sum + s.length);

  Surah surah(int number) => surahs[number - 1];

  bool contains(VerseRef ref) =>
      ref.surah >= 1 &&
      ref.surah <= surahs.length &&
      ref.ayah >= 1 &&
      ref.ayah <= surah(ref.surah).length;

  String verse(VerseRef ref) => surah(ref.surah).verses[ref.ayah - 1];

  /// The verses of [page] of the Madinah mushaf, from 1, cut at the surahs.
  /// Needs the metadata.
  List<VerseRun> runsOfPage(int page) {
    final starts = meta!.pageStarts;
    final last = page < starts.length
        ? refAt(indexOf(starts[page]) - 1)
        : refAt(length - 1);
    final first = starts[page - 1];
    return [
      for (var s = first.surah; s <= last.surah; s++)
        VerseRun(
          s,
          s == first.surah ? first.ayah : 1,
          s == last.surah ? last.ayah : surah(s).length,
        ),
    ];
  }

  /// The whole text in paragraphs: cut where a page of the mushaf starts, or
  /// every so many characters without the metadata.
  late final List<VerseRun> paragraphs = meta == null
      ? [
          for (final s in surahs)
            for (final (from, to) in chunkVerses(s, 1, s.length))
              VerseRun(s.number, from, to),
        ]
      : [
          for (var page = 1; page <= meta!.pageStarts.length; page++)
            ...runsOfPage(page),
        ];

  /// The place of [ref] among all verses, from 0.
  int indexOf(VerseRef ref) => surah(ref.surah).start + ref.ayah - 1;

  /// The verse at an [indexOf].
  VerseRef refAt(int index) {
    RangeError.checkValidIndex(index, this, 'index', length);
    var low = 0;
    var high = surahs.length - 1;
    while (low < high) {
      final middle = (low + high + 1) >> 1;
      if (surahs[middle].start <= index) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return VerseRef(low + 1, index - surahs[low].start + 1);
  }
}

Map<String, String> _attributes(String tag) => {
  for (final match in RegExp(r'(\w+)="([^"]*)"').allMatches(tag))
    match[1]!: match[2]!,
};

Iterable<Map<String, String>> _tags(String xml, String name) =>
    RegExp('<$name\\s[^>]*>')
        .allMatches(xml)
        .map((match) => _attributes(match[0]!));

/// Reads Tanzil's quran-uthmani.xml. The texts are kept exactly as written.
List<Surah> parseTanzilText(String xml) {
  if (xml.contains('&')) {
    throw const FormatException('Unexpected XML entity in the Tanzil file');
  }
  final surahs = <Surah>[];
  final pattern = RegExp(r'<sura\s[^>]*>|<aya\s[^>]*>');
  var start = 0;
  for (final match in pattern.allMatches(xml)) {
    final tag = match[0]!;
    final attributes = _attributes(tag);
    if (tag.startsWith('<sura')) {
      if (int.parse(attributes['index']!) != surahs.length + 1) {
        throw FormatException('Surah out of order: $tag');
      }
      if (surahs.isNotEmpty) start += surahs.last.length;
      surahs.add(
        Surah(
          number: surahs.length + 1,
          name: attributes['name']!,
          verses: [],
          start: start,
        ),
      );
    } else {
      final surah = surahs.removeLast();
      if (int.parse(attributes['index']!) != surah.length + 1) {
        throw FormatException('Verse out of order in surah ${surah.number}');
      }
      surahs.add(
        Surah(
          number: surah.number,
          name: surah.name,
          verses: surah.verses..add(attributes['text']!),
          start: surah.start,
          bismillah: surah.bismillah ?? attributes['bismillah'],
        ),
      );
    }
  }
  return surahs;
}

const _meccan = {'Meccan': true, 'Medinan': false};

/// Adds the names and divisions of Tanzil's quran-data.xml to [surahs]. Throws
/// when the two files do not count the same verses.
QuranText withTanzilData(List<Surah> surahs, String xml) {
  final about = _tags(xml, 'sura').toList();
  if (about.length != surahs.length) {
    throw FormatException('Metadata names ${about.length} surahs');
  }
  List<VerseRef> starts(String name) => [
    for (final tag in _tags(xml, name))
      VerseRef(int.parse(tag['sura']!), int.parse(tag['aya']!)),
  ];
  return QuranText(
    [
      for (final (i, surah) in surahs.indexed)
        if (int.parse(about[i]['index']!) != surah.number ||
            int.parse(about[i]['ayas']!) != surah.length ||
            int.parse(about[i]['start']!) != surah.start)
          throw FormatException('Metadata disagrees on surah ${surah.number}')
        else
          Surah(
            number: surah.number,
            name: surah.name,
            verses: surah.verses,
            start: surah.start,
            bismillah: surah.bismillah,
            latinName: about[i]['tname'],
            meaning: about[i]['ename'],
            meccan: _meccan[about[i]['type']],
          ),
    ],
    meta: QuranMeta(
      juzStarts: starts('juz'),
      quarterStarts: starts('quarter'),
      pageStarts: starts('page'),
      sajdas: starts('sajda').toSet(),
    ),
  );
}

// The asset: Tanzil's notice in lines that start with "#", records that start
// with "=", and one line for each verse, under the record of its surah.

/// [notice] is the copyright block that must travel with the text.
String encodeQuran(QuranText quran, {required String notice}) {
  final out = StringBuffer();
  for (final line in notice.trim().split('\n')) {
    out.writeln('# ${line.trimRight()}');
  }
  void record(List<Object?> fields) => out.writeln('=${fields.join('|')}');
  for (final s in quran.surahs) {
    record(['sura', s.number, s.name, s.bismillah ?? '']);
    if (s.latinName != null) {
      record(['about', s.latinName, s.meaning, s.meccan! ? 1 : 0]);
    }
    for (final verse in s.verses) {
      if (verse.isEmpty ||
          verse.startsWith('=') ||
          verse.startsWith('#') ||
          verse.contains('\n')) {
        throw FormatException('A verse the asset cannot hold: ${s.number}');
      }
      out.writeln(verse);
    }
  }
  if (quran.meta case final meta?) {
    for (final (name, refs) in [
      ('juz', meta.juzStarts),
      ('quarter', meta.quarterStarts),
      ('page', meta.pageStarts),
      ('sajda', meta.sajdas),
    ]) {
      for (final ref in refs) {
        record([name, ref.surah, ref.ayah]);
      }
    }
  }
  return out.toString();
}

QuranText decodeQuran(String asset) {
  final surahs = <Surah>[];
  final parts = <String, List<VerseRef>>{};
  var verses = <String>[];
  var start = 0;
  var head = const <String>[];
  var about = const <String>[];

  void close() {
    if (head.isEmpty) return;
    surahs.add(
      Surah(
        number: int.parse(head[1]),
        name: head[2],
        bismillah: head[3].isEmpty ? null : head[3],
        verses: verses,
        start: start,
        latinName: about.isEmpty ? null : about[1],
        meaning: about.isEmpty ? null : about[2],
        meccan: about.isEmpty ? null : about[3] == '1',
      ),
    );
    start += verses.length;
    verses = [];
    head = about = const [];
  }

  for (final line in asset.split('\n')) {
    if (line.isEmpty || line.startsWith('#')) continue;
    if (!line.startsWith('=')) {
      verses.add(line);
      continue;
    }
    final fields = line.substring(1).split('|');
    switch (fields.first) {
      case 'sura':
        close();
        head = fields;
      case 'about':
        about = fields;
      case final name:
        close();
        (parts[name] ??= []).add(
          VerseRef(int.parse(fields[1]), int.parse(fields[2])),
        );
    }
  }
  close();
  return QuranText(
    surahs,
    meta: parts.isEmpty
        ? null
        : QuranMeta(
            juzStarts: parts['juz'] ?? const [],
            quarterStarts: parts['quarter'] ?? const [],
            pageStarts: parts['page'] ?? const [],
            sajdas: {...?parts['sajda']},
          ),
  );
}

/// Cuts verses [from] to [to] of [surah] into runs of about [size] characters,
/// at the ends of verses, so that a long surah is laid out piece by piece.
List<(int, int)> chunkVerses(Surah surah, int from, int to, {int size = 1200}) {
  final chunks = <(int, int)>[];
  var start = from;
  var length = 0;
  for (var ayah = from; ayah <= to; ayah++) {
    length += surah.verses[ayah - 1].length;
    if (length >= size || ayah == to) {
      chunks.add((start, ayah));
      start = ayah + 1;
      length = 0;
    }
  }
  return chunks;
}
