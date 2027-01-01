import 'dart:io';

import 'package:adhkari/core/recitation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only the library and the recitations open connections', () {
    final network = RegExp(
      r'HttpClient|\b(Raw|Secure|RawSecure|Server)?Socket\b|WebSocket|'
      r'RawDatagramSocket|NetworkImage|Image\.network|package:http/|'
      r'package:dio/',
    );
    final users = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            network.hasMatch(file.readAsStringSync()))
          file.path.replaceAll(r'\', '/'),
    ];
    // Each of them names its own hosts. Nothing else may be added quietly.
    expect(
      users,
      unorderedEquals([
        'lib/core/library_api.dart',
        'lib/core/recitation_net.dart',
        // What a person sends to the library on purpose, to the same server.
        'lib/features/online_library/submissions.dart',
      ]),
    );
    expect(recitationHosts, {'www.mp3quran.net', 'cdn.mp3quran.net'});
  });

  test('the manifest asks for internet and forbids cleartext', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    expect(manifest, contains('android.permission.INTERNET'));
    expect(manifest, contains('android:usesCleartextTraffic="false"'));
    expect(manifest, contains('android:allowBackup="false"'));
  });

  test('push starts off and collects nothing else', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    for (final name in [
      'firebase_messaging_auto_init_enabled',
      'firebase_analytics_collection_enabled',
      'firebase_data_collection_default_enabled',
    ]) {
      expect(
        manifest,
        matches(RegExp('$name"\\s+android:value="false"')),
        reason: name,
      );
    }
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    for (final key in [
      'FirebaseMessagingAutoInitEnabled',
      'FirebaseDataCollectionDefaultEnabled',
      'FIREBASE_ANALYTICS_COLLECTION_ENABLED',
    ]) {
      expect(
        plist,
        matches(RegExp('<key>$key</key>\\s*<false/>')),
        reason: key,
      );
    }
  });
}
