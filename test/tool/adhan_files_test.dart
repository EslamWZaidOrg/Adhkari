import 'dart:io';

import 'package:adhkari/core/settings.dart';
import 'package:flutter_test/flutter_test.dart';

/// A recording that is listed must be complete on both phones.
void main() {
  test('every listed adhan has its files, in the Xcode project too', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync();
    final sources = File('docs/SOURCES.md').readAsStringSync();
    expect(PrayerSound.recordings, isNotEmpty);
    for (final sound in PrayerSound.recordings) {
      final android = File('android/app/src/main/res/raw/${sound.file}.m4a');
      expect(android.existsSync(), isTrue, reason: android.path);
      for (final name in ['${sound.file}.m4a', '${sound.file}.caf']) {
        expect(File('ios/Runner/Sounds/$name').existsSync(), isTrue);
        expect(project, contains('$name in Resources'));
      }
      expect(sources, contains('`${sound.file}`'));
      expect(sound.arabic, isNotEmpty);
      expect(sound.english, isNotEmpty);
    }
  });
}
