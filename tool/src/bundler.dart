import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'quran.dart';
import 'record.dart';
import 'translation.dart';

const _appFields = [
  'id',
  'categories',
  'order',
  'occasion',
  'text_before',
  'text',
  'quran_refs',
  'repeat',
  'virtue',
  'virtue_quote',
  'source_text',
  'grade',
  'grade_by',
  'vocabulary',
  'hadith',
  'priority',
  'review_status',
];

/// A translation is reviewed on its own, so an approved dhikr can ship while
/// its translation is still waiting.
Json? _translation(Json record, {required bool production}) {
  final translation = record['translation_en'] as Json?;
  final status = translation?['review_status'];
  if (translation == null || status == ReviewStatus.rejected) return null;
  if (production && status != ReviewStatus.approved) return null;
  return {
    for (final field in translationFields) field: translation[field],
    for (final field in optionalTranslationFields) field: ?translation[field],
    'review_status': status,
  };
}

/// Selects what ships in the app. Production gets approved records only and
/// refuses to build without any; development gets all but rejected ones
/// and withheld ones that nobody approved yet. [includeUnreviewed] gives
/// production the same adhkar as development; translations stay gated.
Json buildBundle(
  List<Json> records, {
  required bool production,
  required QuranText quran,
  bool includeUnreviewed = false,
}) {
  final kept = records
      .where(
        (r) => production && !includeUnreviewed
            ? r['review_status'] == ReviewStatus.approved
            : r['review_status'] != ReviewStatus.rejected &&
                  (r['withheld'] != true ||
                      r['review_status'] == ReviewStatus.approved),
      )
      .map(
        (r) => {
          for (final field in _appFields) field: r[field],
          'categories': shownCategories(r),
          'quran_refs': [
            for (final ref in (r['quran_refs'] as List).cast<Json>())
              {...ref, 'surah_name': quran.surahName(ref['surah'] as int)},
          ],
          'translation_en': _translation(r, production: production),
        },
      )
      .toList();
  if (production && kept.isEmpty) {
    throw StateError('No approved content. A production build is not allowed.');
  }
  return {
    'schema_version': 1,
    'content_version': sha256
        .convert(utf8.encode(jsonEncode(kept)))
        .toString()
        .substring(0, 8),
    'adhkar': kept,
  };
}
