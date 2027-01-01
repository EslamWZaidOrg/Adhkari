/// The code of a part in a family khatma, carried from phone to phone like the
/// code of a wird (wird_code.dart): no account, no server and no religious
/// text. Pure, so that it can be tested.
///
/// The bytes are "K", a version, the kind, the six bytes of the id of the
/// khatma, the title and a name (each a length, then UTF-8), the part, the
/// number of parts, the first and the last juz, the last day as days since
/// 2020-01-01 in two bytes, and a CRC-32 of all that comes before. The first
/// byte is not a version of a wird code, so an app that only knows wirds says
/// that the code is newer than it, and nothing else happens.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/wird_code.dart';

const juzCount = 30;
const khatmaCodeVersion = 1;
const maxKhatmaCodeLength = 400;

/// The line of a message that carries the code starts with this.
const khatmaCodeMarker = 'ADHKARI-KHATMA:';

/// The address that opens the app on a code, without the code.
const khatmaCodeScheme = 'adhkari://khatma/';

const _magic = 0x4B;
const _idBytes = 6;
const _epoch = '2020-01-01';

/// An invitation to read a part, or the word that it was read.
enum KhatmaCodeKind { invite, done }

sealed class KhatmaCodeResult {
  const KhatmaCodeResult();
}

class KhatmaPartCode extends KhatmaCodeResult {
  const KhatmaPartCode({
    required this.kind,
    required this.id,
    required this.part,
    required this.parts,
    required this.fromJuz,
    required this.toJuz,
    this.title = '',
    this.name = '',
    this.endDay,
  });

  final KhatmaCodeKind kind;

  /// Eight characters of base64url: the same khatma on every phone.
  final String id;

  /// From 1.
  final int part;
  final int parts;
  final int fromJuz;
  final int toJuz;
  final String title;

  /// Who sent the code: the organizer of an invitation, the reader of a done.
  final String name;
  final String? endDay;
}

class KhatmaCodeFailure extends KhatmaCodeResult {
  const KhatmaCodeFailure(this.problem);

  final WirdCodeProblem problem;
}

/// Null for values that no khatma can have.
String? encodeKhatmaCode(KhatmaPartCode code) {
  final KhatmaPartCode(:part, :parts, :fromJuz, :toJuz) = code;
  if (parts < 1 || parts > juzCount || part < 1 || part > parts) return null;
  if (fromJuz < 1 || toJuz > juzCount || fromJuz > toJuz) return null;
  if (!RegExp(r'^[A-Za-z0-9_-]{8}$').hasMatch(code.id)) return null;
  final end = code.endDay == null ? 0 : daysBetween(_epoch, code.endDay!);
  if (code.endDay != null && (end < 1 || end > 0xFFFF)) return null;
  final title = utf8.encode(cleanWirdName(code.title));
  final name = utf8.encode(cleanWirdName(code.name));
  final body = [
    _magic,
    khatmaCodeVersion,
    code.kind.index,
    ...base64Url.decode(code.id),
    title.length,
    ...title,
    name.length,
    ...name,
    part,
    parts,
    fromJuz,
    toJuz,
    end >> 8,
    end & 0xFF,
  ];
  return base64Url.encode([...body, ...codeChecksum(body)]).replaceAll('=', '');
}

/// Reads a code strictly: whatever is wrong with it gives a
/// [KhatmaCodeFailure], never an exception.
KhatmaCodeResult decodeKhatmaCode(String code) {
  const damaged = KhatmaCodeFailure(WirdCodeProblem.damaged);
  if (code.length > maxKhatmaCodeLength) {
    return const KhatmaCodeFailure(WirdCodeProblem.tooLong);
  }
  if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(code)) return damaged;
  try {
    final bytes = base64Url.decode(base64Url.normalize(code));
    if (bytes.length < 6 || bytes[0] != _magic) return damaged;
    final body = Uint8List.sublistView(bytes, 0, bytes.length - 4);
    final checksum = codeChecksum(body);
    for (var i = 0; i < 4; i++) {
      if (bytes[body.length + i] != checksum[i]) return damaged;
    }
    if (body[1] > khatmaCodeVersion) {
      return const KhatmaCodeFailure(WirdCodeProblem.newerVersion);
    }
    var at = 2;
    List<int> take(int length) {
      if (at + length > body.length) throw const FormatException();
      return body.sublist(at, at += length);
    }

    int byte() => take(1).first;

    final kind = byte();
    if (kind >= KhatmaCodeKind.values.length) return damaged;
    final id = base64Url.encode(take(_idBytes));
    final title = utf8.decode(take(byte()));
    final name = utf8.decode(take(byte()));
    final part = byte();
    final parts = byte();
    final fromJuz = byte();
    final toJuz = byte();
    final end = byte() << 8 | byte();
    final result = KhatmaPartCode(
      kind: KhatmaCodeKind.values[kind],
      id: id,
      part: part,
      parts: parts,
      fromJuz: fromJuz,
      toJuz: toJuz,
      title: title,
      name: name,
      endDay: end == 0 ? null : addDays(_epoch, end),
    );
    // There is one way to write a code. Anything else was not written by the
    // app.
    return encodeKhatmaCode(result) == code ? result : damaged;
  } on FormatException {
    return damaged;
  }
}

/// Finds the code of a khatma in a pasted or shared message. Null when the text
/// holds none: it may be a wird. The text is from anyone.
KhatmaCodeResult? findKhatmaCode(String text) {
  if (text.length > maxWirdMessageLength) return null;
  KhatmaCodeFailure? failure;
  final marked = RegExp(
    '(?:$khatmaCodeMarker|$khatmaCodeScheme|#k=)[ \t]*([A-Za-z0-9_-]*)',
    caseSensitive: false,
  );
  for (final match in marked.allMatches(text)) {
    switch (decodeKhatmaCode(match[1]!)) {
      case final KhatmaPartCode code:
        return code;
      case final KhatmaCodeFailure f:
        failure ??= f;
    }
  }
  // A code that was copied by itself.
  for (final match in RegExp('[A-Za-z0-9_-]{20,}').allMatches(text)) {
    if (decodeKhatmaCode(match[0]!) case final KhatmaPartCode code) return code;
  }
  return failure;
}
