import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/suggestions/rotation.dart';
import 'package:adhkari/features/suggestions/suggestion_pool.dart';
import 'package:adhkari/features/suggestions/welcome_rules.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

final _pool = suggestionPool(devContent);

/// The ids of [count] turns, and the rotation after them.
(List<String>, Rotation) _turns(Rotation from, List<Dhikr> pool, int count) {
  var rotation = from;
  return (
    [for (var i = 0; i < count; i++) (rotation = rotation.next(pool)).current!],
    rotation,
  );
}

SuggestionType _typeOf(String id) => suggestionTypeOf(devContent.byId(id)!);

void main() {
  group('pool', () {
    test('the best adhkar bring their virtue', () {
      final best = _pool.where((d) => d.chapters.contains(Chapter.best));
      expect(best.length, greaterThan(30));
      expect(best.where((d) => d.shownVirtue != null).length, greaterThan(30));
    });

    test('has short, general records of every type', () {
      expect(
        {for (final d in _pool) suggestionTypeOf(d)},
        {...SuggestionType.values},
      );
      for (final d in _pool) {
        expect(
          normalizeForSearch(d.text).replaceAll(' ', '').length,
          lessThanOrEqualTo(maxSuggestionLetters),
          reason: d.id,
        );
        expect(
          d.isQuran || d.occasion == null || d.chapters.contains(Chapter.best),
          isTrue,
          reason: d.id,
        );
      }
      expect({for (final d in _pool) searchIndex(d.text)}.length, _pool.length);
    });

    test('is empty for content that has only the wirds', () {
      final content = ContentLibrary(
        version: 't',
        adhkar: [
          for (final d in devContent.adhkar)
            if (d.chapters.isEmpty) d,
        ],
      );
      expect(suggestionPool(content), isEmpty);
      expect(const Rotation(seed: 1).next(const []).current, isNull);
    });
  });

  group('rotation', () {
    test('shows everything once, then starts over', () {
      final (first, after) = _turns(
        const Rotation(seed: 7),
        _pool,
        _pool.length,
      );
      expect(first.toSet().length, _pool.length);
      expect(after.cycle, 0);
      final (second, last) = _turns(after, _pool, _pool.length);
      expect(second.toSet().length, _pool.length);
      expect(last.cycle, 1);
      expect(second.first, isNot(first.last));
      expect(second, isNot(first));
    });

    test('a supplication of the Quran comes every third time', () {
      final quran = _pool
          .where((d) => suggestionTypeOf(d) == SuggestionType.quranDua)
          .length;
      final (ids, _) = _turns(const Rotation(seed: 7), _pool, quran * 3);
      for (final (i, id) in ids.indexed) {
        expect(
          _typeOf(id) == SuggestionType.quranDua,
          i % 3 == 0,
          reason: 'turn $i',
        );
      }
      // The others alternate among themselves too.
      expect(
        {for (final id in ids.take(12)) _typeOf(id)},
        {...SuggestionType.values},
      );
    });

    test('goes on after a restart where it was', () {
      final (_, middle) = _turns(const Rotation(seed: 3), _pool, 40);
      final restored = Rotation.parse(middle.encode())!;
      expect(_turns(restored, _pool, 30).$1, _turns(middle, _pool, 30).$1);
    });

    test('survives a change of content', () {
      final (seen, middle) = _turns(const Rotation(seed: 3), _pool, 20);
      // Some seen and unseen records are gone, one of them the current one.
      final changed = [
        for (final (i, d) in _pool.indexed)
          if (d.id != middle.current && i % 7 != 0) d,
      ];
      final left = {for (final d in changed) d.id}.difference(seen.toSet());
      final (rest, after) = _turns(middle, changed, left.length);
      expect(rest.toSet(), left);
      expect(after.cycle, 0);
    });

    test('ignores a damaged store', () {
      for (final stored in [null, '', '[]', '{"seed":"x"}', '{"seed":1}']) {
        expect(Rotation.parse(stored), isNull, reason: '$stored');
      }
    });
  });

  test('the welcome card rules', () {
    bool show({
      WelcomeMode mode = WelcomeMode.always,
      bool onboarded = true,
      bool fromLink = false,
      bool home = true,
      String? last,
    }) => shouldShowWelcome(
      mode: mode,
      onboarded: onboarded,
      openedFromLink: fromLink,
      homeOnTop: home,
      today: '2026-03-10',
      lastShownDay: last,
    );
    expect(show(), isTrue);
    expect(show(last: '2026-03-10'), isTrue);
    expect(show(onboarded: false), isFalse);
    expect(show(fromLink: true), isFalse);
    expect(show(home: false), isFalse);
    expect(show(mode: WelcomeMode.off), isFalse);
    expect(show(mode: WelcomeMode.daily), isTrue);
    expect(show(mode: WelcomeMode.daily, last: '2026-03-09'), isTrue);
    expect(show(mode: WelcomeMode.daily, last: '2026-03-10'), isFalse);
  });
}
