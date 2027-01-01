import 'dart:io';
import 'dart:math';

import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_memo.dart';
import 'package:adhkari/core/quran_quiz.dart';
import 'package:flutter_test/flutter_test.dart';

final _surahs = parseTanzilText(
  File('content/raw/tanzil/quran-uthmani.xml').readAsStringSync(),
);

/// Everything that must hold for a question, whatever the surah and the seed.
void _check(Surah surah, QuizQuestion q) {
  final keys = [for (final c in q.choices) normalizeForSearch(c.text)];
  expect(keys.toSet(), hasLength(keys.length), reason: 'different choices');
  expect(q.choices.length, inInclusiveRange(2, quizChoices));
  expect(q.answer, inInclusiveRange(0, q.choices.length - 1));
  for (final choice in q.choices) {
    // Cut from the text of the surah, never made or changed.
    expect(
      surah.verses.any((v) => ' $v '.contains(' ${choice.text} ')),
      isTrue,
    );
  }
  final right = q.choices[q.answer].text;
  final pieces = versePieces(surah.verses[q.shown - 1]);
  if (q.kind == QuizKind.next) {
    expect(q.ayah, q.shown + 1);
    expect(surah.verses[q.ayah - 1].startsWith(right), isTrue);
  } else {
    expect(q.ayah, q.shown);
    final start = q.hidden.reduce(min);
    final length = right.split(' ').length;
    expect(pieces.sublist(start).join(' ').startsWith(right), isTrue);
    expect(q.hidden, containsAll([start]));
    expect(length, greaterThan(0));
  }
}

void main() {
  test('what each level hides', () {
    expect(quizHidden(QuizLevel.first, 8), {0});
    expect(quizHidden(QuizLevel.quarter, 8), {3, 7});
    expect(quizHidden(QuizLevel.quarter, 3), {2});
    expect(quizHidden(QuizLevel.half, 6), {1, 3, 5});
    expect(quizHidden(QuizLevel.all, 3), {0, 1, 2});
    for (final level in QuizLevel.values) {
      expect(quizHidden(level, 1), {0});
    }
  });

  test('questions of short, long and repeating surahs hold', () {
    // Al-Kawthar, al-Ikhlas, ar-Rahman, al-Mursalat, al-Kafirun and the
    // longest verses there are.
    for (final (number, from, to) in [
      (108, 1, 3),
      (112, 1, 4),
      (55, 1, 78),
      (77, 10, 50),
      (109, 1, 6),
      (2, 280, 286),
    ]) {
      final surah = _surahs[number - 1];
      for (final level in QuizLevel.values) {
        for (var seed = 0; seed < 5; seed++) {
          final quiz = makeQuiz(surah, from, to, level, Random(seed));
          expect(quiz.length, greaterThanOrEqualTo(to - from + 1));
          for (final question in quiz) {
            _check(surah, question);
          }
        }
      }
    }
  });

  test('the same seed gives the same questions', () {
    List<String> run(int seed) => [
      for (final q in makeQuiz(
        _surahs[111],
        1,
        4,
        QuizLevel.half,
        Random(seed),
      ))
        '${q.kind} ${q.ayah} ${q.answer} ${[for (final c in q.choices) c.text]}',
    ];
    expect(run(7), run(7));
  });

  test('a verse that repeats never has two right followers', () {
    final surah = _surahs[54]; // ar-Rahman
    final keys = [for (final v in surah.verses) normalizeForSearch(v)];
    final repeated = [
      for (var i = 0; i < keys.length - 1; i++)
        if (keys.where((k) => k == keys[i]).length > 1) i + 1,
    ];
    expect(repeated, isNotEmpty);
    var asked = 0;
    for (var seed = 0; seed < 40; seed++) {
      for (final q in makeQuiz(surah, 1, 78, QuizLevel.first, Random(seed))) {
        if (q.kind != QuizKind.next || !repeated.contains(q.shown)) continue;
        asked++;
        // Told apart by the verse before it.
        expect(q.before, q.shown > 1 ? q.shown - 1 : null);
        final followers = {
          for (var i = 0; i < keys.length - 1; i++)
            if (keys[i] == keys[q.shown - 1])
              normalizeForSearch(
                versePieces(surah.verses[i + 1]).take(6).join(' '),
              ),
        };
        for (final (i, choice) in q.choices.indexed) {
          if (i == q.answer) continue;
          expect(followers, isNot(contains(normalizeForSearch(choice.text))));
        }
      }
    }
    expect(asked, greaterThan(0));
  });
}
