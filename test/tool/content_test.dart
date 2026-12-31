import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/bundler.dart';
import '../../tool/src/csv.dart';
import '../../tool/src/hadeethenc.dart';
import '../../tool/src/importer.dart';
import '../../tool/src/owner_file.dart';
import '../../tool/src/quran.dart';
import '../../tool/src/quran_duas.dart';
import '../../tool/src/record.dart';
import '../../tool/src/review.dart';
import '../../tool/src/translation.dart';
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
  'missing_sections': <String, dynamic>{'sleep': 'ناقص'},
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

  group('translation', () {
    List<Json> english(String text) => [
      for (final order in [1, 2])
        {'order': order, 'translation': '$text $order', 'fadl': 'virtue'},
    ];
    ReviewResult decide(Map<int, String> cells, {int row = 1}) {
      final rows = decodeCsv(buildTranslationCsv(records));
      cells.forEach((column, value) => rows[row][column] = value);
      return applyTranslationReview(
        records: records,
        csv: encodeCsv(rows),
        now: DateTime.utc(2026),
      );
    }

    final decision = TCol.all.indexOf(TCol.decision);
    final reviewer = TCol.all.indexOf(TCol.reviewer);
    final approveIt = {decision: 'معتمد', reviewer: 'مترجم'};
    Json translation(int i) => records[i]['translation_en'] as Json;

    setUp(() => importEnglish(records: records, items: english('text')));

    test('is a draft, and leaves out verses', () {
      expect(translation(0)['text'], 'text 1');
      expect(translation(0)['review_status'], 'pending');
      expect(translation(1)['text'], isNull);
    });

    test('does not change the hash of a sheet that was already sent', () {
      final before = contentHash(records[0]);
      expect(decide(approveIt).refused, isEmpty);
      expect(contentHash(records[0]), before);
    });

    test('ships in production only after its own approval', () {
      review(records, fill(sheet(records), 1, approve));
      Object? shipped() =>
          (buildBundle(records, production: true, quran: quran)['adhkar']
                  as List)
              .single['translation_en'];
      expect(shipped(), isNull);
      decide(approveIt);
      expect((shipped()! as Json)['text'], 'text 1');
      expect(validateRecords(records, quran), isEmpty);
    });

    test('keeps its review when the import runs again', () {
      decide(approveIt);
      records = runImport(items, records).records;
      expect(importEnglish(records: records, items: english('text')), isEmpty);
      expect(translation(0)['review_status'], 'approved');
    });

    test('is reviewed again when either language changes', () {
      decide(approveIt);
      expect(importEnglish(records: records, items: english('new')), [
        'morning-evening-001',
      ]);
      expect(translation(0)['review_status'], 'pending');

      decide(approveIt);
      final csv = fill(sheet(records), 1, {...approve, Col.fixText: 'مصحح'});
      review(records, csv);
      expect(translation(0)['review_status'], 'pending');

      decide(approveIt);
      records = runImport([item(1, 'نص مختلف'), items[1]], records).records;
      expect(translation(0)['review_status'], 'pending');
    });

    test('refuses unsafe rows', () {
      expect(decide({decision: 'معتمد'}).refused, hasLength(1));
      final shown = TCol.all.indexOf(TCol.text);
      expect(decide({...approveIt, shown: 'edited'}).refused, hasLength(1));
      final csv = buildTranslationCsv(records);
      expect(isTranslationSheet(csv), isTrue);
      expect(isTranslationSheet(sheet(records)), isFalse);
    });
  });

  group('owner file', () {
    ImportResult add(List<List<String>> rows) => importOwnerFile(
      csv: [OwnerCol.all, ...rows],
      quran: quran,
      previous: records,
    );
    const text = ['نوم', '1', '', 'نص', '', '٣', '', 'مرجع', ''];
    const verses = ['نوم + استيقاظ', '2', '', '', '1:1-2', '1', '', 'م', ''];

    test('adds pending records next to the others', () {
      final result = add([text, verses]).records;
      expect(result.map((r) => r['id']), [
        'sleep-001', 'sleep-002', 'morning-evening-001', //
        'morning-evening-002',
      ]);
      expect(result[0]['repeat'], 3);
      expect(result[0]['review_status'], 'pending');
      expect(result[1]['text'], 'كِتَـٰب قلم\nباب');
      expect(result[1]['categories'], ['sleep', 'waking']);
      expect(validateRecords(result, quran), isEmpty);
      expect(buildTodo(records, rules), contains('ناقص\n'));
      expect(buildTodo(result, rules), isNot(contains('- ناقص\n')));
    });

    test('refuses incomplete or unclear rows', () {
      for (final (column, value) in [
        (OwnerCol.categories, 'ظهر'),
        (OwnerCol.order, ''),
        (OwnerCol.repeat, 'كتير'),
        (OwnerCol.text, ''),
        (OwnerCol.verses, '1:1'),
      ]) {
        final row = [...text]..[OwnerCol.all.indexOf(column)] = value;
        expect(() => add([row]), throwsFormatException, reason: column);
      }
      expect(() => add([text, text]), throwsFormatException);
    });

    test('the template has the expected columns', () {
      final file = File('content/templates/new_adhkar.csv');
      expect(decodeCsv(file.readAsStringSync()).single, OwnerCol.all);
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

    test('production can take pending records when told to', () {
      final bundle = buildBundle(
        records,
        production: true,
        quran: quran,
        includeUnreviewed: true,
      );
      expect(bundle['adhkar'], hasLength(records.length));
    });

    test('development keeps pending and drops rejected records', () {
      const reject = {Col.decision: 'مرفوض', Col.reviewer: 'مراجع'};
      review(records, fill(sheet(records), 1, reject));
      final bundle = buildBundle(records, production: false, quran: quran);
      expect((bundle['adhkar'] as List).single['id'], 'morning-evening-002');
    });

    test('withheld records ship only after a reviewer approves them', () {
      List<Object?> ids({required bool production}) => [
        for (final r
            in buildBundle(
                  records,
                  production: production,
                  quran: quran,
                )['adhkar']
                as List)
          (r as Json)['id'],
      ];
      markWithheld(records, {
        'withheld': ['morning-evening-001'],
      });
      expect(ids(production: false), ['morning-evening-002']);
      review(records, fill(sheet(records), 1, approve));
      expect(ids(production: false), contains('morning-evening-001'));
      expect(ids(production: true), ['morning-evening-001']);
      expect(
        () => markWithheld(records, {
          'withheld': ['x'],
        }),
        throwsFormatException,
      );
    });
  });

  group('hadith excerpts', () {
    // Plain words, not religious text.
    const source =
        'قال: «البَيتُ كَبيرٌ، والبابُ صَغيرٌ» ثلاثًا وثلاثين. البيت بعيد.';

    test('are cut out unchanged, without the marks around them', () {
      expect(excerpt(source, 'والباب', 'صغير'), 'والبابُ صَغيرٌ');
      expect(excerpt(source, 'البيت', 'كبير', nth: 1), 'البَيتُ كَبيرٌ');
      expect(excerpt('He said: ‘Big house’.', 'big', 'house'), 'Big house');
    });

    test('fail when the words are missing or not clear', () {
      expect(() => excerpt(source, 'شجرة', 'صغير'), throwsFormatException);
      expect(() => excerpt(source, 'البيت', 'كبير'), throwsFormatException);
      expect(() => excerpt(source, 'والباب', 'كبير'), throwsFormatException);
    });

    test('take the count from the words of the hadith only', () {
      expect(statedCount(source, 'ثلاثا وثلاثين'), 33);
      expect(() => statedCount(source, 'سبع مرات'), throwsFormatException);
      expect(() => statedCount(source, 'البيت'), throwsFormatException);
    });

    test('a review survives a new import until the hadith changes', () {
      List<Json> run(String text, List<Json> previous) => importHadeethEnc(
        selection: const {
          'adhkar': [
            {
              'hadith': 7,
              'categories': ['food'],
              'occasion': 'موقف',
              'from': 'والباب',
              'to': 'صغير',
            },
          ],
        },
        arabic: {
          '7': {
            'hadith_text': text,
            'takhrij': 'مرجع',
            'grade': 'حكم',
            'word_meanings': '...',
          },
        },
        english: const {},
        version: 'v',
        quran: quran,
        previous: previous,
      ).records;
      final list = run(source, const []);
      expect(list.single['vocabulary'], isNull);
      expect(list.single['review_status'], 'pending');
      expect(validateRecords(list, quran), isEmpty);
      final result = review(
        list,
        fill(sheet(list), 1, {...approve, Col.fixOccasion: 'موقف آخر'}),
      );
      expect(result.refused, isEmpty);
      expect(validateRecords(list, quran), isEmpty);

      final same = run(source, list);
      expect(same.single['review_status'], 'approved');
      expect(same.single['occasion'], 'موقف آخر');
      final changed = run('$source زيادة', list);
      expect(changed.single['review_status'], 'pending');
    });
  });

  group('quoted virtue', () {
    // Plain words, not religious text.
    const source = 'قال: قلم باب، كتاب ورق. حبر';
    ImportResult run(Json virtue, [List<Json> previous = const []]) =>
        importHadeethEnc(
          selection: {
            'adhkar': [
              {
                'hadith': 7,
                'categories': ['food'],
                'from': 'حبر',
                'to': 'حبر',
                ...virtue,
              },
            ],
          },
          arabic: const {
            '7': {
              'hadith_text': source,
              'takhrij': 'مرجع',
              'grade': 'حكم',
              'word_meanings': '',
            },
          },
          english: const {},
          version: 'v',
          quran: quran,
          previous: previous,
        );
    const cut = {'virtue_from': 'باب', 'virtue_to': 'ورق'};
    Json quoted() => run(cut).records.single;

    test('is cut from the hadith unchanged', () {
      expect(quoted()['virtue_quote'], 'باب، كتاب ورق');
      expect(validateRecords([quoted()], quran), isEmpty);
      expect(
        () => run(const {'virtue_from': 'شجرة', 'virtue_to': 'ورق'}),
        throwsFormatException,
      );
    });

    test('must be a part of the hadith', () {
      for (final text in ['باب كتاب', '', ' قلم ']) {
        expect(
          validateRecords([
            {...quoted(), 'virtue_quote': text},
          ], quran),
          contains(contains('not a part of the hadith')),
          reason: text,
        );
      }
    });

    test('changes the hash only of a record that has one', () {
      final plain = run(const {}).records.single;
      expect(plain.containsKey('virtue_quote'), isFalse);
      expect(contentHash({...plain, 'virtue_quote': null}), contentHash(plain));
      expect(contentHash(quoted()), isNot(contentHash(plain)));

      // A record that gains a quote is reviewed again.
      final list = run(const {}).records;
      review(list, fill(sheet(list), 1, approve));
      final again = run(cut, list);
      expect(again.reopened, ['hadith-7']);
      expect(again.records.single['review_status'], 'pending');
    });

    test('has its own columns, which older sheets may lack', () {
      final list = run(cut).records;
      expect(
        decodeCsv(sheet(list))[1][Col.all.indexOf(Col.virtueQuote)],
        'باب، كتاب ورق',
      );

      final wrong = fill(sheet(list), 1, {
        ...approve,
        Col.fixVirtueQuote: 'شجرة',
      });
      expect(review(list, wrong).refused, hasLength(1));
      final removed = fill(sheet(list), 1, {
        ...approve,
        Col.fixVirtueQuote: deleteWord,
      });
      expect(review(list, removed).refused, isEmpty);
      expect(list.single['virtue_quote'], isNull);
      expect(validateRecords(list, quran), isEmpty);

      List<List<String>> old(List<Json> records) {
        final rows = decodeCsv(fill(sheet(records), 1, approve));
        final drop = {Col.virtueQuote, Col.fixVirtueQuote};
        return [
          for (final row in rows)
            [
              for (final (i, cell) in row.indexed)
                if (!drop.contains(Col.all[i])) cell,
            ],
        ];
      }

      final unchanged = run(const {}).records;
      expect(review(unchanged, encodeCsv(old(unchanged))).refused, isEmpty);
      // A sheet sent before the record had a quote is refused.
      final stale = encodeCsv(old(run(const {}).records));
      final result = review(run(cut).records, stale);
      expect(result.refused.single, contains('تغيّر'));
    });
  });

  group('verse excerpts', () {
    final verses = QuranText.parse('''
<sura index="1" name="s">
  <aya index="1" text="قلم باب كتاب" />
  <aya index="2" text="ورق حبر" />
</sura>
''');
    ImportResult import(Json entry) => importQuranDuas(
      selection: {
        'adhkar': [
          {'surah': 1, 'from_aya': 1, 'to_aya': 2, ...entry},
        ],
      },
      quran: verses,
      version: 'v',
      previous: const [],
    );
    Json record(Json entry) => import(entry).records.single;

    test('are cut between words and marked as parts', () {
      final r = record({'from': 'باب', 'to': 'ورق'});
      expect(r['text'], 'باب كتاب\nورق');
      expect(r['quran_refs'], [
        {'surah': 1, 'from': 1, 'to': 2, 'cut_start': true, 'cut_end': true},
      ]);
      expect(validateRecords([r], verses), isEmpty);
    });

    test('whole verses carry no mark', () {
      final r = record({'from': 'قلم', 'to': 'حبر'});
      expect(r['quran_refs'], [
        {'surah': 1, 'from': 1, 'to': 2},
      ]);
      expect(validateRecords([r], verses), isEmpty);
    });

    test('refuse words that are not in the verse', () {
      expect(() => record({'from': 'ورق'}), throwsFormatException);
    });

    test('are refused when the text or the mark is wrong', () {
      final cut = record({'from': 'باب'});
      for (final text in [
        'اب كتاب\nورق حبر',
        'باب كتا\nورق حبر',
        'باب كتاب\nورق',
        'قلم باب كتاب\nورق حبر',
      ]) {
        expect(
          validateRecords([
            {...cut, 'text': text},
          ], verses),
          contains(contains('differs from Tanzil')),
          reason: text,
        );
      }
    });

    test('reach the app with their marks', () {
      final bundle = buildBundle(
        [
          record({
            'from': 'باب',
            'categories': ['istighfar'],
          }),
        ],
        production: false,
        quran: verses,
      );
      final r = (bundle['adhkar'] as List).single as Json;
      expect(r['categories'], ['quran_duas', 'istighfar']);
      expect((r['quran_refs'] as List).single, containsPair('cut_start', true));
    });
  });

  group('extra categories', () {
    test('do not change what a reviewer approved', () {
      final records = runImport(items).records;
      final before = [for (final r in records) contentHash(r)];
      final id = records.first['id'] as String;
      addMemberships(records, {
        'also_in': {
          'istighfar': [id],
        },
      });
      expect(records.first['also_in'], ['istighfar']);
      expect([for (final r in records) contentHash(r)], before);
      expect(validateRecords(records, quran), isEmpty);
      final bundle = buildBundle(records, production: false, quran: quran);
      expect(
        ((bundle['adhkar'] as List).first as Json)['categories'],
        contains('istighfar'),
      );
      addMemberships(records, const {});
      expect(records.first.containsKey('also_in'), isFalse);
    });

    test('must name a record', () {
      expect(
        () => addMemberships([], {
          'also_in': {
            'istighfar': ['x'],
          },
        }),
        throwsFormatException,
      );
    });
  });

  test('the review hash of a record has not changed its form', () {
    // Sheets already sent to reviewers carry hashes made this way.
    expect(
      contentHash({
        'id': 'a',
        'categories': ['duas'],
        'text_before': null,
        'text': 'قلم',
        'quran_refs': const <Object>[],
        'repeat': 1,
        'virtue': null,
        'source_text': 'مرجع',
        'vocabulary': null,
        'also_in': ['istighfar'],
      }),
      hashOf([
        'a',
        ['duas'],
        null,
        'قلم',
        <Object>[],
        1,
        null,
        'مرجع',
        null,
      ]),
    );
  });

  test('a short hadith stands alone and is not counted', () {
    final record = runImport(items).records.first;
    List<String> check(Json changes) => validateRecords([
      {...record, ...changes},
    ], quran);
    const alone = {
      'categories': ['hadiths'],
      'repeat': 1,
    };
    expect(check(alone), isEmpty);
    expect(check({...alone, 'repeat': 3}), hasLength(1));
    expect(
      check({
        ...alone,
        'categories': ['hadiths', 'duas'],
      }),
      hasLength(1),
    );
    expect(
      check({
        ...alone,
        'also_in': ['istighfar'],
      }),
      hasLength(1),
    );
  });

  test('the review sheet round trips the new categories', () {
    final record = {
      ...runImport(items).records.first,
      'categories': ['quran_duas', 'istighfar'],
    };
    final records = [record];
    final result = applyReview(
      csv: fill(sheet(records), 1, approve),
      records: records,
      now: DateTime.utc(2026),
    );
    expect(result.refused, isEmpty);
    expect(records.single['categories'], ['quran_duas', 'istighfar']);
  });
}
