import 'package:flutter_test/flutter_test.dart';

import '../../tool/src/quran.dart';
import '../../tool/src/record.dart';
import '../../tool/src/validator.dart';

void main() {
  test('content/adhkar.json passes the validator', () {
    final records = readRecords();
    expect(records, isNotEmpty);
    expect(validateRecords(records, QuranText.load()), isEmpty);
  });
}
