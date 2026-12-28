import 'dart:io';

import 'package:adhkari/core/app_info.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the shown version matches pubspec.yaml', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version:'));
    expect(line.split(':').last.trim().split('+').first, appVersion);
  });
}
