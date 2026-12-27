import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/csv.dart';

void main() {
  const rows = [
    ['id', 'text'],
    ['1', 'line one\nline "two", end; tab\t'],
    ['2', ''],
  ];

  test('round trip keeps quotes, delimiters and line breaks', () {
    final csv = encodeCsv(rows);
    expect(csv.codeUnitAt(0), 0xFEFF);
    expect(decodeCsv(csv), rows);
  });

  test('reads files that Excel saved with another delimiter', () {
    expect(decodeCsv('a;b\r\n1;"x,y"\r\n'), [
      ['a', 'b'],
      ['1', 'x,y'],
    ]);
    expect(decodeCsv('a\tb\n1\t2'), [
      ['a', 'b'],
      ['1', '2'],
    ]);
  });

  test('refuses an unclosed quote', () {
    expect(() => decodeCsv('a,"b'), throwsFormatException);
  });
}
