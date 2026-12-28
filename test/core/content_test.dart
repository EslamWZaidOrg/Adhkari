import 'package:adhkari/core/content.dart';
import 'package:flutter_test/flutter_test.dart';

// Placeholder words only. Real religious text never belongs in tests.
Dhikr dhikr(
  List<String> categories, {
  List<Map<String, Object>> refs = const [],
}) => Dhikr.fromJson({
  'id': 'a',
  'categories': categories,
  'order': 1,
  'text': 'قلم',
  'quran_refs': refs,
  'repeat': 1,
});

void main() {
  test('every chapter is found by its name in the content file and routes', () {
    for (final chapter in Chapter.values) {
      expect(Chapter.fromCategory(chapter.category), chapter);
      expect(Chapter.fromCategory(chapter.name), chapter);
    }
    expect(dhikr(['quran_duas']).chapters, {Chapter.quranDuas});
  });

  test('only short hadiths are not counted', () {
    expect(dhikr(['hadiths']).isCounted, isFalse);
    expect(dhikr(['hadiths']).kinds, isEmpty);
    expect(dhikr(['istighfar']).isCounted, isTrue);
  });

  test('a verse cut before its end takes no verse number', () {
    final d = dhikr(
      ['quran_duas'],
      refs: [
        {'surah_name': 's', 'from': 1, 'to': 2, 'cut_end': true},
      ],
    );
    expect(d.quranRefs.single.isPart, isTrue);
    expect(d.endsVerse(0), isTrue);
    expect(d.endsVerse(1), isFalse);
  });
}
