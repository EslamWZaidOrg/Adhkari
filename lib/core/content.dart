import 'dart:convert';

import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Groups of adhkar for an occasion. They are read one by one and have no
/// daily progress, unlike [WirdKind].
enum Chapter {
  /// A selection from the other sections, put there by 'also_in'.
  best,
  places,
  adhan,
  prayer,
  food,
  travel,
  hajj,
  nature,
  distress,
  illness,
  funeral,
  life,
  duas,
  quranDuas,
  istighfar,
  dhikr,
  hadiths;

  /// The name used in the content file.
  String get category => this == quranDuas ? 'quran_duas' : name;

  /// Accepts the content file's name and [name], which routes use.
  static Chapter? fromCategory(String? value) =>
      values.where((c) => c.category == value || c.name == value).firstOrNull;
}

class QuranRef {
  const QuranRef(
    this.surahName,
    this.from,
    this.to, {
    this.cutStart = false,
    this.cutEnd = false,
  });

  final String surahName;
  final int from;
  final int to;

  /// The text starts after the beginning of the first verse.
  final bool cutStart;

  /// The text stops before the end of the last verse.
  final bool cutEnd;

  /// Not the whole of its verses, so it must not be shown as if it were.
  bool get isPart => cutStart || cutEnd;
}

/// The English rendering of a dhikr. It is reviewed separately.
class Translation {
  const Translation({
    required this.reviewed,
    this.text,
    this.transliteration,
    this.virtue,
    this.source,
    this.vocabulary,
    this.occasion,
    this.hadith,
  });

  factory Translation.fromJson(Map<String, dynamic> json) => Translation(
    text: json['text'] as String?,
    transliteration: json['transliteration'] as String?,
    virtue: json['virtue'] as String?,
    source: json['source_text'] as String?,
    vocabulary: json['vocabulary'] as String?,
    occasion: json['occasion'] as String?,
    hadith: json['hadith'] as String?,
    reviewed: json['review_status'] == 'approved',
  );

  final String? text;
  final String? transliteration;
  final String? virtue;
  final String? source;
  final String? vocabulary;
  final String? occasion;
  final String? hadith;
  final bool reviewed;
}

class Dhikr {
  Dhikr({
    required this.id,
    required this.kinds,
    required this.order,
    required this.text,
    required this.repeat,
    required this.reviewed,
    this.chapters = const {},
    this.occasion,
    this.hadith,
    this.textBefore,
    this.quranRefs = const [],
    this.virtue,
    this.virtueQuote,
    this.source,
    this.grade,
    this.gradeBy,
    this.vocabulary,
    this.priority,
    this.english,
  });

  factory Dhikr.fromJson(Map<String, dynamic> json) => Dhikr(
    id: json['id'] as String,
    kinds: {
      for (final category in json['categories'] as List)
        ?WirdKind.fromCategory(category as String),
    },
    chapters: {
      for (final category in json['categories'] as List)
        ?Chapter.fromCategory(category as String),
    },
    order: json['order'] as int,
    occasion: json['occasion'] as String?,
    hadith: json['hadith'] as String?,
    text: json['text'] as String,
    textBefore: json['text_before'] as String?,
    quranRefs: [
      for (final ref in json['quran_refs'] as List)
        QuranRef(
          ref['surah_name'] as String,
          ref['from'] as int,
          ref['to'] as int,
          cutStart: ref['cut_start'] == true,
          cutEnd: ref['cut_end'] == true,
        ),
    ],
    repeat: json['repeat'] as int,
    virtue: json['virtue'] as String?,
    virtueQuote: json['virtue_quote'] as String?,
    source: json['source_text'] as String?,
    grade: json['grade'] as String?,
    gradeBy: json['grade_by'] as String?,
    vocabulary: json['vocabulary'] as String?,
    priority: json['priority'] as int?,
    reviewed: json['review_status'] == 'approved',
    english: switch (json['translation_en']) {
      final Map<String, dynamic> t => Translation.fromJson(t),
      _ => null,
    },
  );

  final String id;
  final Set<WirdKind> kinds;
  final Set<Chapter> chapters;
  final int order;

  /// When it is said, for adhkar that belong to one situation.
  final String? occasion;

  /// The whole hadith that the text was taken from.
  final String? hadith;

  /// For verses, one verse per line.
  final String text;
  final String? textBefore;
  final List<QuranRef> quranRefs;
  final int repeat;
  final String? virtue;

  /// The words of [hadith] that state the virtue, cut out unchanged.
  final String? virtueQuote;
  final String? source;
  final String? grade;
  final String? gradeBy;
  final String? vocabulary;

  /// Set by the reviewer. 1 is the most important.
  final int? priority;
  final bool reviewed;
  final Translation? english;

  bool get isQuran => quranRefs.isNotEmpty;

  /// What the source says about the reward, in its own words.
  String? get shownVirtue => virtue ?? virtueQuote;

  /// Short hadiths are read and shared: no counter, wird or suggestion to
  /// memorize.
  bool get isCounted => !chapters.contains(Chapter.hadiths);

  /// Whether line [index] of a Quran [text] reaches the end of its verse, so
  /// that the verse number may follow it.
  bool endsVerse(int index) {
    var line = 0;
    for (final ref in quranRefs) {
      line += ref.to - ref.from + 1;
      if (index == line - 1) return !ref.cutEnd;
    }
    return true;
  }

  late final List<String> words = splitWords(text);
  late final String index = [
    searchIndex(text),
    normalizeForSearch(occasion ?? ''),
    normalizeForSearch(english?.occasion ?? ''),
    normalizeForSearch(english?.text ?? ''),
    normalizeForSearch(english?.transliteration ?? ''),
  ].join('\n');
}

class ContentLibrary {
  ContentLibrary({required this.version, required List<Dhikr> adhkar})
    : adhkar = List.unmodifiable(
        [...adhkar]..sort((a, b) => a.order.compareTo(b.order)),
      );

  factory ContentLibrary.parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    return ContentLibrary(
      version: json['content_version'] as String,
      adhkar: [
        for (final item in json['adhkar'] as List)
          Dhikr.fromJson(item as Map<String, dynamic>),
      ],
    );
  }

  final String version;
  final List<Dhikr> adhkar;
  late final Map<String, Dhikr> _byId = {for (final d in adhkar) d.id: d};

  Dhikr? byId(String id) => _byId[id];

  late final Map<WirdKind, List<Dhikr>> _byKind = {
    for (final kind in WirdKind.values)
      kind: [
        for (final d in adhkar)
          if (d.kinds.contains(kind)) d,
      ],
  };

  List<Dhikr> of(WirdKind kind) => _byKind[kind]!;

  late final Map<Chapter, List<Dhikr>> _byChapter = {
    for (final chapter in Chapter.values)
      chapter: [
        for (final d in adhkar)
          if (d.chapters.contains(chapter)) d,
      ],
  };

  List<Dhikr> inChapter(Chapter chapter) => _byChapter[chapter]!;

  bool has(WirdKind kind) => of(kind).isNotEmpty;

  late final bool hasEnglish = adhkar.any((d) => d.english != null);

  List<Dhikr> search(String query) {
    final wanted = normalizeForSearch(query);
    if (wanted.isEmpty) return const [];
    return [
      for (final d in adhkar)
        if (d.index.contains(wanted)) d,
    ];
  }

  /// The wird to offer when the clock says [kind]. Falls back to the closest
  /// one that has content.
  WirdKind? available(WirdKind kind) {
    if (has(kind)) return kind;
    for (final other in const [
      WirdKind.evening,
      WirdKind.morning,
      WirdKind.sleep,
    ]) {
      if (has(other)) return other;
    }
    return null;
  }
}

/// Overridden in main() after the asset is loaded.
final contentProvider = Provider<ContentLibrary>(
  (ref) => throw UnimplementedError('contentProvider must be overridden'),
);

/// True in the "dev" flavor, which shows unreviewed content.
final showsUnreviewedProvider = Provider<bool>((ref) => false);
