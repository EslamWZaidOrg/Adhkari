/// The questions that test what was memorized. Every word shown, right or
/// wrong, is cut from the surah's own text at its spaces, never changed.
/// Pure, so that it can be tested.
library;

import 'dart:math';

import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_memo.dart';

/// How much of a verse is hidden.
enum QuizLevel { first, quarter, half, all }

/// Say the hidden part, choose the verse that follows, or the missing word.
enum QuizKind { recall, next, word }

const quizChoices = 3;

/// The most words of an answer that is offered, and of a following verse.
const _answerWords = 4;
const _verseWords = 6;

/// An offered answer. [cut] when its verse goes on after it.
typedef QuizChoice = ({String text, bool cut});

class QuizQuestion {
  const QuizQuestion({
    required this.kind,
    required this.ayah,
    required this.shown,
    required this.choices,
    required this.answer,
    this.hidden = const {},
    this.before,
  });

  final QuizKind kind;

  /// The verse that is tested: the one to come back to when it is missed.
  final int ayah;

  /// The verse on the screen: [ayah], or for [QuizKind.next] the one before.
  final int shown;

  /// The places of the hidden words of [shown], as [versePieces] cuts it.
  final Set<int> hidden;

  /// A verse shown above [shown], to tell where it is.
  final int? before;

  final List<QuizChoice> choices;

  /// The place of the right one in [choices].
  final int answer;
}

Set<int> quizHidden(QuizLevel level, int words) => switch (level) {
  _ when words <= 1 => {0},
  QuizLevel.first => {0},
  QuizLevel.quarter => {
    for (var i = 3; i < words; i += 4) i,
    if (words < 4) words - 1,
  },
  QuizLevel.half => {for (var i = 1; i < words; i += 2) i},
  QuizLevel.all => {for (var i = 0; i < words; i++) i},
};

/// Two answers that only differ in their marks would look the same.
String _key(String text) => normalizeForSearch(text);

/// The [right] answer among others of [near], then of [far], all different.
/// Null without at least one other.
(List<QuizChoice>, int)? _offer(
  QuizChoice right,
  Iterable<QuizChoice> near,
  Iterable<QuizChoice> far,
  Set<String> wrongToOffer,
  Random random,
) {
  final taken = {_key(right.text), ...wrongToOffer};
  final others = <QuizChoice>[];
  for (final pool in [near, far]) {
    for (final choice in pool.toList()..shuffle(random)) {
      if (others.length == quizChoices - 1) break;
      if (taken.add(_key(choice.text))) others.add(choice);
    }
  }
  if (others.isEmpty) return null;
  final answer = random.nextInt(others.length + 1);
  return ([...others]..insert(answer, right), answer);
}

class _Quiz {
  _Quiz(Surah surah, this.random)
    : verses = [for (final verse in surah.verses) versePieces(verse)];

  final List<List<String>> verses;
  final Random random;

  List<String> words(int ayah) => verses[ayah - 1];

  /// [length] words of [ayah] from [start].
  QuizChoice cut(int ayah, int start, int length) => (
    text: words(ayah).sublist(start, start + length).join(' '),
    cut: start + length < words(ayah).length,
  );

  QuizChoice opening(int ayah) =>
      cut(ayah, 0, min(_verseWords, words(ayah).length));

  /// A question about the words of [ayah] from [start], asked over [hidden].
  QuizQuestion? gap(
    QuizKind kind,
    int ayah, {
    required int start,
    required int length,
    required Set<int> hidden,
  }) {
    final total = words(ayah).length;
    // Runs of as many words elsewhere. Those that stand at the same end of
    // their verse are the harder ones to tell apart.
    final near = <QuizChoice>[];
    final far = <QuizChoice>[];
    // What would be right here too, from a verse that is the same around it.
    final same = <String>{};
    String around(int a) => [
      for (final (i, word) in words(a).indexed)
        if (i < start || i >= start + length) _key(word),
    ].join(' ');
    final context = around(ayah);
    for (var other = 1; other <= verses.length; other++) {
      final size = words(other).length;
      if (size == total && length < total && around(other) == context) {
        same.add(_key(cut(other, start, length).text));
      }
      for (var at = 0; at + length <= size; at++) {
        final end = start + length == total;
        final fits = start == 0
            ? at == 0
            : end
            ? at + length == size
            : at > 0;
        (fits ? near : far).add(cut(other, at, length));
      }
    }
    final offered = _offer(cut(ayah, start, length), near, far, same, random);
    if (offered == null) return null;
    return QuizQuestion(
      kind: kind,
      ayah: ayah,
      shown: ayah,
      hidden: hidden,
      // With nothing of the verse left, the one before tells where it is.
      before: hidden.length == total && ayah > 1 ? ayah - 1 : null,
      choices: offered.$1,
      answer: offered.$2,
    );
  }

  QuizQuestion? recall(int ayah, QuizLevel level) {
    final hidden = quizHidden(level, words(ayah).length);
    final start = hidden.reduce(min);
    var length = 1;
    while (length < _answerWords && hidden.contains(start + length)) {
      length++;
    }
    return gap(
      QuizKind.recall,
      ayah,
      start: start,
      length: length,
      hidden: hidden,
    );
  }

  QuizQuestion? word(int ayah) {
    final total = words(ayah).length;
    // Not the first word where there is another: it opens the verse.
    final at = total == 1 ? 0 : 1 + random.nextInt(total - 1);
    return gap(QuizKind.word, ayah, start: at, length: 1, hidden: {at});
  }

  /// What comes after [ayah].
  QuizQuestion? next(int ayah) {
    final text = _key(words(ayah).join(' '));
    final alike = [
      for (var a = 1; a <= verses.length; a++)
        if (_key(words(a).join(' ')) == text) a,
    ];
    // Whatever follows any verse that reads the same is not a wrong answer.
    final follow = {
      for (final a in alike)
        if (a < verses.length) _key(opening(a + 1).text),
    };
    final offered = _offer(
      opening(ayah + 1),
      [
        for (var a = 1; a <= verses.length; a++)
          if (a != ayah) opening(a),
      ],
      // Only a surah too short for two others offers the verse on screen.
      [opening(ayah)],
      follow,
      random,
    );
    if (offered == null) return null;
    return QuizQuestion(
      kind: QuizKind.next,
      ayah: ayah + 1,
      shown: ayah,
      before: alike.length > 1 && ayah > 1 ? ayah - 1 : null,
      choices: offered.$1,
      answer: offered.$2,
    );
  }
}

/// The test of the verses [from] to [to]: each verse with the hiding of
/// [level], then a few questions of the other kinds.
List<QuizQuestion> makeQuiz(
  Surah surah,
  int from,
  int to,
  QuizLevel level,
  Random random,
) {
  final quiz = _Quiz(surah, random);
  final extra = [
    for (var a = from; a < to; a++) (QuizKind.next, a),
    for (var a = from; a <= to; a++) (QuizKind.word, a),
  ]..shuffle(random);
  return [
    for (var a = from; a <= to; a++) ?quiz.recall(a, level),
    for (final (kind, a) in extra.take(max(1, (to - from + 1) ~/ 2)))
      ?(kind == QuizKind.next ? quiz.next(a) : quiz.word(a)),
  ];
}
