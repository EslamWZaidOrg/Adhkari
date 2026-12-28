import 'package:adhkari/core/arabic_text.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

void main() {
  // Plain words, not religious text.
  test('search ignores marks and letter variants', () {
    expect(normalizeForSearch('مَدْرَسَةٌ'), normalizeForSearch('مدرسه'));
    expect(normalizeForSearch('أحمد'), normalizeForSearch('احمد'));
    expect(normalizeForSearch('مستشفى'), normalizeForSearch('مستشفي'));
    expect(normalizeForSearch('  كتـــاب '), 'كتاب');
  });

  test('every dhikr is found by a part of its own text', () {
    for (final d in devContent.adhkar) {
      final part = d.words.take(3).join(' ');
      expect(devContent.search(part), contains(d), reason: d.id);
      expect(
        devContent.search(normalizeForSearch(part)),
        contains(d),
        reason: '${d.id} without marks',
      );
    }
    expect(devContent.search(''), isEmpty);
    expect(devContent.search('كمبيوتر'), isEmpty);
  });

  test('numbers in both digit styles', () {
    expect(formatNumber(1205, eastern: true), '١٢٠٥');
    expect(formatNumber(1205, eastern: false), '1205');
    expect(parseNumber('١٢٠٥'), 1205);
    expect(parseNumber(' 33 '), 33);
    expect(parseNumber('abc'), isNull);
  });
}
