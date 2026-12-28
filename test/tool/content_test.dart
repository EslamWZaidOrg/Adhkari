import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/bundler.dart';
import '../../tool/src/csv.dart';
import '../../tool/src/importer.dart';
import '../../tool/src/quran.dart';
import '../../tool/src/record.dart';
import '../../tool/src/review.dart';
import '../../tool/src/validator.dart';

// Placeholder words only. Real religious text never belongs in tests.
final quran = QuranText.parse('''
<sura index="1" name="s">
  <aya index="1" text="كِتَـٰب قلم" />
  <aya index="2" text="باب" />
</sura>
''');

const rules = <String, dynamic>{
  'quran_refs': {
    '2': [
      {'surah': 1, 'from': 1, 'to': 2},
    ],
  },
  'flags': {
    '1': ['سؤال'],
  },
  'missing_sections': <String>[],
};

Json item(int order, String content, {int type = 0, String source = 'مرجع'}) =>
    {
      'order': order,
      'content': content,
      'count': 3,
      'type': type,
      'fadl': '',
      'source': source,
      'explanation_of_hadith_vocabulary': '- شرح',
    };

final items = [item(1, 'نص أول'), item(2, 'تمهيد ﴿كتاب قلم* باب﴾. [س 1]')];

ImportResult runImport(List<Json> items, [List<Json> previous = const []]) =>
    importSeenArabic(
      items: items,
      rules: rules,
      quran: quran,
      commit: 'c',
      previous: previous,
    );

String sheet(List<Json> records) => buildReviewCsv(
  records: records,
  rules: rules,
  hadithByOrder: const {},
  hadeethEnc: const [],
);

/// Fills cells the way a reviewer would.
String fill(String csv, int row, Map<String, String> cells) {
  final rows = decodeCsv(csv);
  cells.forEach((col, value) => rows[row][Col.all.indexOf(col)] = value);
  return encodeCsv(rows);
}

const approve = {
  Col.decision: 'معتمد',
  Col.reviewer: 'مراجع',
  Col.grade: 'حكم',
  Col.gradeBy: 'عالم',
  Col.priority: '٢',
};

ReviewResult review(List<Json> records, String csv) =>
    applyReview(records: records, csv: csv, now: DateTime.utc(2026));

void main() {
  late List<Json> records;
  setUp(() => records = runImport(items).records);

  group('import', () {
    test('takes verses from Tanzil and keeps what precedes them', () {
      expect(records[1]['text'], 'كِتَـٰب قلم\nباب');
      expect(records[1]['text_before'], 'تمهيد');
    });

    test('never approves and never states a grade', () {
      for (final r in records) {
        expect(r['review_status'], 'pending');
        expect(r['grade'], isNull);
      }
    });

    test('fails when a verse mapping is wrong or missing', () {
      expect(() => runImport([item(2, '﴿شيء آخر﴾')]), throwsFormatException);
      expect(() => runImport([item(3, '﴿باب﴾')]), throwsFormatException);
    });

    test('quotes authenticity wording but not book titles', () {
      expect(suggestGrade('رواه فلان، وحسّنه فلان، ص3'), 'وحسّنه فلان');
      expect(suggestGrade('صحيح البخاري: 1، صحيح مسلم: 2'), isNull);
    });

    test('running again keeps review decisions', () {
      review(records, fill(sheet(records), 1, approve));
      final again = runImport(items, records);
      expect(jsonEncode(again.records), jsonEncode(records));
      expect(again.reopened, isEmpty);
    });

    test('a changed source sends an approved record back to pending', () {
      review(records, fill(sheet(records), 1, approve));
      final again = runImport([item(1, 'نص مختلف'), items[1]], records);
      expect(again.reopened, ['morning-evening-001']);
      expect(again.records[0]['review_status'], 'pending');
      expect(again.records[0]['text'], 'نص مختلف');
      expect(again.records[0]['reviewed_by'], isNull);
      expect(again.records[0]['grade'], 'حكم');
    });
  });

  group('review', () {
    test('an untouched sheet changes nothing', () {
      final before = jsonEncode(records);
      final result = review(records, sheet(records));
      expect(result.applied, isEmpty);
      expect(result.refused, isEmpty);
      expect(jsonEncode(records), before);
    });

    test('approval is stored and passes validation', () {
      final result = review(records, fill(sheet(records), 1, approve));
      expect(result.refused, isEmpty);
      expect(records[0]['review_status'], 'approved');
      expect(records[0]['priority'], 2);
      expect(records[0]['reviewed_at'], '2026-01-01');
      expect(validateRecords(records, quran), isEmpty);
    });

    test('corrections come only from the correction columns', () {
      final csv = fill(sheet(records), 1, {
        ...approve,
        Col.fixText: 'نص مصحح',
        Col.fixCategories: 'صباح',
        Col.fixVocabulary: deleteWord,
      });
      expect(review(records, csv).refused, isEmpty);
      expect(records[0]['text'], 'نص مصحح');
      expect(records[0]['categories'], ['morning']);
      expect(records[0]['vocabulary'], isNull);
      expect(validateRecords(records, quran), isEmpty);
      expect(runImport(items, records).records[0]['text'], 'نص مصحح');
    });

    test('refuses a row whose record changed after the export', () {
      final csv = fill(sheet(records), 1, approve);
      records[0]['text'] = 'نص جديد';
      expect(review(records, csv).refused, hasLength(1));
      expect(records[0]['review_status'], 'pending');
    });

    test('refuses unsafe rows and leaves the record untouched', () {
      final cases = <Map<String, String>>[
        {...approve, Col.text: 'نص متغير'},
        {...approve, Col.reviewer: ''},
        {...approve, Col.grade: ''},
        {...approve, Col.decision: 'تمام'},
        {...approve, Col.fixRepeat: '0'},
        {...approve, Col.fixCategories: 'ظهر'},
        {...approve, Col.fixSource: deleteWord},
      ];
      final before = jsonEncode(records);
      for (final cells in cases) {
        final result = review(records, fill(sheet(records), 1, cells));
        expect(result.refused, hasLength(1), reason: '$cells');
        expect(jsonEncode(records), before);
      }
    });

    test('verses need no grade, and their text cannot be edited', () {
      const noGrade = {Col.decision: 'معتمد', Col.reviewer: 'مراجع'};
      final csv = fill(sheet(records), 2, {...noGrade, Col.fixText: 'x'});
      expect(review(records, csv).refused, hasLength(1));
      final ok = review(records, fill(sheet(records), 2, noGrade));
      expect(ok.refused, isEmpty);
      expect(validateRecords(records, quran), isEmpty);
    });
  });

  group('validate', () {
    test('reports each broken rule', () {
      void expectError(void Function(Json) breakIt, String message) {
        final copy = (jsonDecode(jsonEncode(records)) as List).cast<Json>();
        breakIt(copy[1]);
        expect(validateRecords(copy, quran).join(), contains(message));
      }

      expectError((r) => r['id'] = records[0]['id'], 'duplicate id');
      expectError((r) => r['text'] = ' ', 'empty text');
      expectError((r) => r['repeat'] = 0, 'repeat');
      expectError((r) => r['text'] = 'كتاب قلم\nباب', 'Tanzil');
      expectError((r) => r['review_status'] = 'approved', 'without a reviewer');
      expectError((r) {
        r['review_status'] = 'approved';
        r['quran_refs'] = <Json>[];
      }, 'without a grade');
    });

    test('detects edits made after approval', () {
      review(records, fill(sheet(records), 1, approve));
      records[0]['virtue'] = 'إضافة';
      expect(
        validateRecords(records, quran).join(),
        contains('changed after approval'),
      );
    });
  });

  group('bundle', () {
    test('production refuses to build without approved content', () {
      expect(
        () => buildBundle(records, production: true, quran: quran),
        throwsStateError,
      );
    });

    test('production keeps approved records only', () {
      review(records, fill(sheet(records), 1, approve));
      final bundle = buildBundle(records, production: true, quran: quran);
      expect((bundle['adhkar'] as List).single['id'], 'morning-evening-001');
    });

    test('development keeps pending and drops rejected records', () {
      const reject = {Col.decision: 'مرفوض', Col.reviewer: 'مراجع'};
      review(records, fill(sheet(records), 1, reject));
      final bundle = buildBundle(records, production: false, quran: quran);
      expect((bundle['adhkar'] as List).single['id'], 'morning-evening-002');
    });
  });
}
