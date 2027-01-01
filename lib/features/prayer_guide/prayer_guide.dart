/// What there is to know about each prayer. The texts come from the asset that
/// tool/bundle_content.dart writes from content/prayer_guide.json.
library;

import 'dart:convert';

import 'package:adhkari/core/prayer_times.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// In the order of the page.
enum GuideSection {
  times('times'),
  rakaat('rakaat'),
  sunnah('sunnah'),
  voice('voice'),
  howTo('how_to'),
  virtue('virtue'),
  verses('verses'),
  hadiths('hadiths');

  const GuideSection(this.key);

  /// The name in the content file.
  final String key;
}

sealed class GuideQuote {
  const GuideQuote(this.text);

  /// Exactly as the source has it.
  final String text;
}

class GuideVerse extends GuideQuote {
  const GuideVerse(
    super.text, {
    required this.surahName,
    required this.ayah,
    required this.tafsir,
  });

  final String surahName;
  final int ayah;
  final String tafsir;
}

/// The column of the source that a summary line was cut from.
enum SummaryField { text, explanation, benefits }

class GuideHadith extends GuideQuote {
  const GuideHadith(
    super.text, {
    required this.number,
    required this.explanation,
    required this.grade,
    required this.takhrij,
    this.step,
    this.summary,
    this.summaryField,
  });

  final String number;

  /// The explanation of HadeethEnc, whole.
  final String explanation;
  final String grade;
  final String takhrij;

  /// The step of the prayer it is shown for, in "how to pray" only.
  final String? step;

  /// A line cut unchanged from the source, and from which part of it.
  final String? summary;
  final SummaryField? summaryField;
}

class PrayerGuide {
  const PrayerGuide(this._items, {required this.hadithVersion});

  factory PrayerGuide.parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    final items = (json['items'] as List).cast<Map<String, dynamic>>();
    return PrayerGuide(hadithVersion: json['hadith_version'] as String, [
      for (final item in items)
        (
          section: item['section'] as String,
          prayers: (item['prayers'] as List).cast<String>(),
          quote: switch (item) {
            {'verse': final Map<String, dynamic> v} => GuideVerse(
              v['text'] as String,
              surahName: v['surah_name'] as String,
              ayah: v['ayah'] as int,
              tafsir: v['tafsir'] as String,
            ),
            _ => GuideHadith(
              item['hadith']['text'] as String,
              number: item['hadith']['number'] as String,
              explanation: item['hadith']['explanation'] as String,
              grade: item['hadith']['grade'] as String,
              takhrij: item['hadith']['takhrij'] as String,
              step: item['step'] as String?,
              summary: item['summary']?['text'] as String?,
              summaryField: switch (item['summary']?['field']) {
                'hadith_text' => SummaryField.text,
                'explanation' => SummaryField.explanation,
                'benefits' => SummaryField.benefits,
                _ => null,
              },
            ),
          },
        ),
    ]);
  }

  final List<({String section, List<String> prayers, GuideQuote quote})> _items;
  final String hadithVersion;

  /// The sections of [prayer] that have something to show, in order.
  Map<GuideSection, List<GuideQuote>> of(PrayerTime prayer) {
    final sections = <GuideSection, List<GuideQuote>>{};
    for (final section in GuideSection.values) {
      final quotes = [
        for (final item in _items)
          if (item.section == section.key && item.prayers.contains(prayer.name))
            item.quote,
      ];
      if (quotes.isNotEmpty) sections[section] = quotes;
    }
    return sections;
  }
}

const prayerGuideAsset =
    'assets/content/${appFlavor == 'prod' ? 'prod' : 'dev'}/prayer_guide.json';

final prayerGuideProvider = FutureProvider<PrayerGuide>(
  (ref) async => PrayerGuide.parse(
    await rootBundle.loadString(prayerGuideAsset, cache: false),
  ),
);
