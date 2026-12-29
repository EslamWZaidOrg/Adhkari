import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// The code points that a TrueType file has a glyph for, from its "cmap" table
/// (formats 4 and 12).
Set<int> _codePoints(String path) {
  final data = ByteData.sublistView(File(path).readAsBytesSync());
  int u16(int at) => data.getUint16(at);
  int u32(int at) => data.getUint32(at);
  var cmap = -1;
  for (var i = 0; i < u16(4); i++) {
    final record = 12 + i * 16;
    final tag = String.fromCharCodes(
      Uint8List.sublistView(data, record, record + 4),
    );
    if (tag == 'cmap') cmap = u32(record + 8);
  }
  final found = <int>{};
  for (var i = 0; i < u16(cmap + 2); i++) {
    final table = cmap + u32(cmap + 8 + i * 8);
    switch (u16(table)) {
      case 4:
        final segments = u16(table + 6) ~/ 2;
        final ends = table + 14;
        final starts = ends + segments * 2 + 2;
        final deltas = starts + segments * 2;
        final offsets = deltas + segments * 2;
        for (var s = 0; s < segments; s++) {
          final start = u16(starts + s * 2);
          final end = u16(ends + s * 2);
          final offset = u16(offsets + s * 2);
          for (var c = start; c <= end && c != 0xFFFF; c++) {
            final glyph = offset == 0
                ? (c + u16(deltas + s * 2)) & 0xFFFF
                : u16(offsets + s * 2 + offset + (c - start) * 2);
            if (glyph != 0) found.add(c);
          }
        }
      case 12:
        for (var g = 0; g < u32(table + 12); g++) {
          final group = table + 16 + g * 12;
          for (var c = u32(group); c <= u32(group + 4); c++) {
            found.add(c);
          }
        }
    }
  }
  return found;
}

void main() {
  final source = File('lib/app/icons.dart').readAsStringSync();
  final icons = RegExp(
    r'static const IconData (\w+) = IconData\(\s*0x([0-9a-f]+),\s*fontFamily: _(regular|fill)',
  ).allMatches(source).toList();
  final fonts = {
    'regular': _codePoints('assets/fonts/Phosphor.ttf'),
    'fill': _codePoints('assets/fonts/Phosphor-Fill.ttf'),
  };

  test('every icon has a glyph in its bundled font', () {
    // Nothing escapes the pattern above.
    expect(icons.length, 'static const IconData '.allMatches(source).length);
    expect(icons.length, greaterThan(60));
    for (final icon in icons) {
      expect(
        fonts[icon[3]],
        contains(int.parse(icon[2]!, radix: 16)),
        reason: icon[1],
      );
    }
  });
}
