import 'dart:convert';
import 'dart:math';

import 'package:adhkari/core/wird_code.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';

/// A code around any bytes, with a right checksum, as another app version
/// could write it.
String _seal(List<int> body) {
  var crc = 0xFFFFFFFF;
  for (final byte in body) {
    crc ^= byte;
    for (var i = 0; i < 8; i++) {
      crc = crc & 1 == 1 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  crc ^= 0xFFFFFFFF;
  return base64Url
      .encode([
        ...body,
        for (var shift = 24; shift >= 0; shift -= 8) (crc >> shift) & 0xFF,
      ])
      .replaceAll('=', '');
}

WirdCodeProblem? _problem(WirdCodeResult result) =>
    result is WirdCodeFailure ? result.problem : null;

void main() {
  final counted = devContent.adhkar.where((d) => d.isCounted).toList();
  final twenty = [
    for (final d in counted.take(20)) (id: d.id, times: d.repeat),
  ];

  SharedWird read(String code) => decodeWirdCode(code) as SharedWird;

  test('carries the name, the order and the times', () {
    final code = encodeWirdCode(twenty.reversed.toList(), name: 'بيت العيلة')!;
    final wird = read(code);
    expect(wird.name, 'بيت العيلة');
    expect(wird.entries, twenty.reversed.toList());
    expect(code, matches(RegExp(r'^[A-Za-z0-9_-]+$')));
    expect(read(encodeWirdCode(twenty)!).name, isEmpty);
  });

  test('twenty adhkar and the longest name stay short', () {
    final code = encodeWirdCode([
      for (final d in counted.reversed.take(20)) (id: d.id, times: 1000),
    ], name: 'ﷺ' * 40)!;
    expect(code.length, lessThan(600));
    expect(read(code).name.runes.length, maxWirdNameLength);
  });

  test('every record of the content can be carried', () {
    final all = [
      for (final d in devContent.adhkar) (id: d.id, times: d.repeat),
    ];
    for (var i = 0; i < all.length; i += maxWirdCodeAdhkar) {
      final part = all.sublist(i, min(i + maxWirdCodeAdhkar, all.length));
      expect(read(encodeWirdCode(part)!).entries, part);
    }
  });

  test('a written code keeps its meaning', () {
    // Pinned: codes that were sent must read the same in later versions.
    final wird = read(
      'AQrYqNmK2KrZhtinBQGTK2QC24MEAQMDAp4CAQQHBwAIeF9uZXctaWToB2aRF8w',
    );
    expect(wird.name, 'بيتنا');
    expect(wird.entries, [
      (id: 'hadith-5523', times: 100),
      (id: 'hadith-66011-1', times: 3),
      (id: 'quran-2-286', times: 1),
      (id: 'morning-evening-007', times: 7),
      (id: 'x_new-id', times: 1000),
    ]);
  });

  test('what cannot be carried gives no code', () {
    expect(encodeWirdCode([]), isNull);
    expect(encodeWirdCode([(id: 'a', times: 0)]), isNull);
    expect(encodeWirdCode([(id: 'a', times: 1001)]), isNull);
    expect(encodeWirdCode([(id: 'a', times: 1), (id: 'a', times: 2)]), isNull);
    expect(encodeWirdCode([(id: 'has space', times: 1)]), isNull);
    expect(
      encodeWirdCode([
        for (var i = 0; i <= maxWirdCodeAdhkar; i++)
          (id: 'hadith-$i', times: 1),
      ]),
      isNull,
    );
  });

  test('the largest wird is carried', () {
    final largest = [
      for (var i = 0; i < maxWirdCodeAdhkar; i++)
        (id: 'hadith-${9999000 + i}-9', times: 1000),
    ];
    final code = encodeWirdCode(largest, name: 'x' * 30)!;
    expect(code.length, lessThanOrEqualTo(maxWirdCodeLength));
    expect(read(code).entries, largest);
  });

  test('a name is one line of plain text', () {
    expect(cleanWirdName('  a\n\tb\u0007\u202Ec  '), 'a bc');
    expect(cleanWirdName('x' * 100), 'x' * maxWirdNameLength);
    expect(cleanWirdName('a' * 29 + ' b'), 'a' * 29);
    // A lone half of a pair.
    expect(cleanWirdName('a\uD800'), 'a');
  });

  test('random damage is always refused, never thrown', () {
    final code = encodeWirdCode(twenty, name: 'name')!;
    const letters =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_ =.!';
    final random = Random(7);
    for (var i = 0; i < 3000; i++) {
      final at = random.nextInt(code.length);
      final other = letters[random.nextInt(letters.length)];
      final damaged = switch (i % 4) {
        0 => code.replaceRange(at, at + 1, other),
        1 => code.substring(0, at),
        2 => code.replaceRange(at, at, other),
        _ => [
          for (var j = 0; j < random.nextInt(200); j++)
            letters[random.nextInt(letters.length)],
        ].join(),
      };
      if (damaged == code) continue;
      expect(decodeWirdCode(damaged), isA<WirdCodeFailure>(), reason: damaged);
    }
    // Right checksum over random bytes.
    for (var i = 0; i < 3000; i++) {
      final body = [
        1,
        for (var j = random.nextInt(40); j > 0; j--) random.nextInt(256),
      ];
      expect(() => decodeWirdCode(_seal(body)), returnsNormally);
    }
  });

  test('each problem has its own answer', () {
    // Version, no name, one dhikr: hadith 5, once.
    expect(decodeWirdCode(_seal([1, 0, 1, 1, 5, 1])), isA<SharedWird>());
    expect(
      _problem(decodeWirdCode(_seal([2, 9, 9, 9]))),
      WirdCodeProblem.newerVersion,
    );
    expect(
      _problem(decodeWirdCode(_seal([1, 0, 1, 1, 5, 0]))),
      WirdCodeProblem.outOfRange,
    );
    expect(
      _problem(decodeWirdCode(_seal([1, 0, 1, 1, 5, 0xE9, 7]))),
      WirdCodeProblem.outOfRange,
    );
    expect(
      _problem(decodeWirdCode(_seal([1, 0, 2, 1, 5, 1, 1, 5, 1]))),
      WirdCodeProblem.duplicate,
    );
    // Empty, bytes left over, and more adhkar than any wird.
    expect(_problem(decodeWirdCode(_seal([1, 0, 0]))), WirdCodeProblem.damaged);
    expect(
      _problem(decodeWirdCode(_seal([1, 0, 1, 1, 5, 1, 0]))),
      WirdCodeProblem.damaged,
    );
    expect(
      _problem(decodeWirdCode(_seal([1, 0, 0xFF, 0x7F]))),
      WirdCodeProblem.tooLong,
    );
    expect(_problem(decodeWirdCode('a' * 7000)), WirdCodeProblem.tooLong);
    expect(_problem(decodeWirdCode('')), WirdCodeProblem.damaged);
  });

  group('finding the code in a message', () {
    final code = encodeWirdCode(twenty)!;

    test('after the marker, in a link, or alone', () {
      for (final text in [
        code,
        '  $code\n',
        'hello\n$wirdCodeMarker$code\nbye',
        'مرحبا\n\u200F$wirdCodeMarker$code\u200F',
        '$wirdCodeScheme$code',
        'https://example.org/adhkari/#w=$code',
        'here $code thanks',
        // The link was cut, the marked line was not.
        'https://example.org/#w=${code.substring(0, 9)}\n'
            '$wirdCodeMarker$code',
      ]) {
        expect(findWirdCode(text), isA<SharedWird>(), reason: text);
      }
    });

    test('and says what is wrong when there is none', () {
      for (final (text, problem) in [
        ('', WirdCodeProblem.notFound),
        ('صباح الخير', WirdCodeProblem.notFound),
        ('Congratulations on everything', WirdCodeProblem.notFound),
        ('$wirdCodeScheme${code.substring(0, 20)}', WirdCodeProblem.damaged),
        ('$wirdCodeMarker\n', WirdCodeProblem.damaged),
        (code.substring(1), WirdCodeProblem.damaged),
        (
          'x ${_seal([2, 0, 0, 0, 0, 0, 0, 0, 0])}',
          WirdCodeProblem.newerVersion,
        ),
        ('$code${' ' * maxWirdMessageLength}', WirdCodeProblem.tooLong),
      ]) {
        expect(_problem(findWirdCode(text)), problem, reason: text);
      }
    });

    test('quickly, in the longest text that is looked into', () {
      for (final text in [
        'a' * maxWirdMessageLength,
        '$wirdCodeMarker ' * 1000,
        'abcdefghijkl ' * 1500,
      ]) {
        final watch = Stopwatch()..start();
        expect(findWirdCode(text), isA<WirdCodeFailure>());
        expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
      }
    });
  });
}
