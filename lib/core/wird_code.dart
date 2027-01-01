/// The code that carries a wird from one phone to another, with no account and
/// no network. Pure, so that it can be tested.
///
/// It holds an optional short name that the sender typed, and for each dhikr the
/// id of its record and the number of times. It holds no religious text: the
/// receiving app shows its own record of each id.
///
/// The bytes are a version, the name (length, then UTF-8), the number of adhkar,
/// each dhikr, and a CRC-32 of all that comes before. They are written as
/// base64url without padding. The version and the checksum keep their places in
/// every later version, so that an old app can tell a newer code from a damaged
/// one.
///
/// An id is packed by its shape, never by its place in a list, so that a code
/// means the same with any version of the content.
library;

import 'dart:convert';
import 'dart:typed_data';

const wirdCodeVersion = 1;
const maxWirdCodeAdhkar = 500;
const maxWirdCodeLength = 6000;

/// In characters as Unicode counts them.
const maxWirdNameLength = 30;

/// Longer text than this is not looked into: far more than the longest message.
const maxWirdMessageLength = 20000;

/// The line of a message that carries the code starts with this.
const wirdCodeMarker = 'ADHKARI-WIRD:';

/// The address that opens the app on a code, without the code.
const wirdCodeScheme = 'adhkari://wird/';

/// The largest number of times a code can carry. The same as in a stored wird.
const _maxTimes = 1000;
const _maxLiteralId = 32;

typedef WirdCodeEntry = ({String id, int times});

sealed class WirdCodeResult {
  const WirdCodeResult();
}

class SharedWird extends WirdCodeResult {
  const SharedWird(this.name, this.entries);

  /// Empty when the sender gave none.
  final String name;
  final List<WirdCodeEntry> entries;
}

enum WirdCodeProblem {
  /// The text holds no code at all.
  notFound,

  /// Cut off, changed, or not a code.
  damaged,
  tooLong,
  newerVersion,

  /// A number of times that no wird can have.
  outOfRange,

  /// The same dhikr twice.
  duplicate,
}

class WirdCodeFailure extends WirdCodeResult {
  const WirdCodeFailure(this.problem);

  final WirdCodeProblem problem;
}

/// A name as it is carried: one line of plain text, without control characters
/// or the marks that turn the direction of text, at most [maxWirdNameLength].
String cleanWirdName(String name) {
  final plain = name
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(
        RegExp(r'(?![\u200C\u200D])[\p{Cc}\p{Cf}\p{Cs}]', unicode: true),
        '',
      )
      .replaceAll(RegExp(' {2,}'), ' ')
      .trim();
  return String.fromCharCodes(plain.runes.take(maxWirdNameLength)).trim();
}

/// Null when there is nothing to send, or it cannot be carried: an empty or
/// huge wird, the same dhikr twice, or a number out of range.
String? encodeWirdCode(List<WirdCodeEntry> entries, {String name = ''}) {
  if (entries.isEmpty || entries.length > maxWirdCodeAdhkar) return null;
  final nameBytes = utf8.encode(cleanWirdName(name));
  final bytes = BytesBuilder()
    ..addByte(wirdCodeVersion)
    ..addByte(nameBytes.length)
    ..add(nameBytes);
  _writeNumber(bytes, entries.length);
  final seen = <String>{};
  for (final (:id, :times) in entries) {
    if (times < 1 || times > _maxTimes || !seen.add(id)) return null;
    if (!_writeId(bytes, id)) return null;
    _writeNumber(bytes, times);
  }
  final body = bytes.takeBytes();
  final code = base64Url
      .encode([...body, ...codeChecksum(body)])
      .replaceAll('=', '');
  return code.length > maxWirdCodeLength ? null : code;
}

/// Reads a code strictly: whatever is wrong with it gives a [WirdCodeFailure],
/// never an exception.
WirdCodeResult decodeWirdCode(String code) {
  const damaged = WirdCodeFailure(WirdCodeProblem.damaged);
  if (code.length > maxWirdCodeLength) {
    return const WirdCodeFailure(WirdCodeProblem.tooLong);
  }
  if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(code)) return damaged;
  try {
    final bytes = base64Url.decode(base64Url.normalize(code));
    if (bytes.length < 5) return damaged;
    final body = Uint8List.sublistView(bytes, 0, bytes.length - 4);
    final checksum = codeChecksum(body);
    for (var i = 0; i < 4; i++) {
      if (bytes[body.length + i] != checksum[i]) return damaged;
    }
    final reader = _Reader(body);
    final version = reader.byte();
    if (version > wirdCodeVersion) {
      return const WirdCodeFailure(WirdCodeProblem.newerVersion);
    }
    if (version != wirdCodeVersion) return damaged;
    final name = utf8.decode(reader.take(reader.byte()));
    final count = reader.number();
    if (count == 0) return damaged;
    if (count > maxWirdCodeAdhkar) {
      return const WirdCodeFailure(WirdCodeProblem.tooLong);
    }
    final entries = <WirdCodeEntry>[];
    final seen = <String>{};
    for (var i = 0; i < count; i++) {
      final id = reader.id();
      final times = reader.number();
      if (times < 1 || times > _maxTimes) {
        return const WirdCodeFailure(WirdCodeProblem.outOfRange);
      }
      if (!seen.add(id)) {
        return const WirdCodeFailure(WirdCodeProblem.duplicate);
      }
      entries.add((id: id, times: times));
    }
    // There is one way to write a wird. Anything else, such as bytes left over
    // or a name that was not cleaned, was not written by the app.
    if (encodeWirdCode(entries, name: name) != code) return damaged;
    return SharedWird(name, entries);
  } on FormatException {
    return damaged;
  }
}

/// Finds the code in a whole pasted or shared message: after the marker, in a
/// link, or on its own. A code that reads well wins over a damaged one. The
/// text is from anyone, so its length is checked before it is looked into.
WirdCodeResult findWirdCode(String text) {
  if (text.length > maxWirdMessageLength) {
    return const WirdCodeFailure(WirdCodeProblem.tooLong);
  }
  WirdCodeFailure? failure;
  final marked = RegExp(
    '(?:$wirdCodeMarker|$wirdCodeScheme|#w=)[ \t]*([A-Za-z0-9_-]*)',
    caseSensitive: false,
  );
  for (final match in marked.allMatches(text)) {
    switch (decodeWirdCode(match[1]!)) {
      case final SharedWird wird:
        return wird;
      case final WirdCodeFailure f:
        failure ??= f;
    }
  }
  // A code that was copied by itself. Ordinary long words fail the checksum.
  for (final match in RegExp('[A-Za-z0-9_-]{12,}').allMatches(text)) {
    switch (decodeWirdCode(match[0]!)) {
      case final SharedWird wird:
        return wird;
      case final WirdCodeFailure f:
        if (f.problem != WirdCodeProblem.damaged || match[0] == text.trim()) {
          failure ??= f;
        }
    }
  }
  return failure ?? const WirdCodeFailure(WirdCodeProblem.notFound);
}

/// The shapes of the ids of the content, and the tag of each. Ids of any other
/// shape are written letter by letter.
const _literalTag = 0;
const _hadithTag = 1;
const _hadithPartTag = 2;
const _quranTag = 3;
const _morningEveningTag = 4;

const _number = r'(0|[1-9]\d{0,6})';
final _hadith = RegExp('^hadith-$_number\$');
final _hadithPart = RegExp('^hadith-$_number-$_number\$');
final _quran = RegExp('^quran-$_number-$_number\$');
final _morningEvening = RegExp(r'^morning-evening-(\d{3})$');

bool _writeId(BytesBuilder bytes, String id) {
  for (final (tag, shape) in [
    (_hadithTag, _hadith),
    (_hadithPartTag, _hadithPart),
    (_quranTag, _quran),
    (_morningEveningTag, _morningEvening),
  ]) {
    final match = shape.firstMatch(id);
    if (match == null) continue;
    bytes.addByte(tag);
    for (var i = 1; i <= match.groupCount; i++) {
      _writeNumber(bytes, int.parse(match[i]!));
    }
    return true;
  }
  if (id.length > _maxLiteralId || !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id)) {
    return false;
  }
  bytes
    ..addByte(_literalTag)
    ..addByte(id.length)
    ..add(ascii.encode(id));
  return true;
}

/// Seven bits to a byte, the lowest first.
void _writeNumber(BytesBuilder bytes, int value) {
  var rest = value;
  while (rest >= 0x80) {
    bytes.addByte(rest & 0x7F | 0x80);
    rest >>= 7;
  }
  bytes.addByte(rest);
}

class _Reader {
  _Reader(this._bytes);

  final Uint8List _bytes;
  var _at = 0;

  Uint8List take(int length) {
    if (_at + length > _bytes.length) throw const FormatException();
    final part = Uint8List.sublistView(_bytes, _at, _at + length);
    _at += length;
    return part;
  }

  int byte() => take(1).first;

  int number() {
    var value = 0;
    for (var shift = 0; shift < 28; shift += 7) {
      final next = byte();
      value |= (next & 0x7F) << shift;
      if (next < 0x80) return value;
    }
    throw const FormatException();
  }

  String id() => switch (byte()) {
    _literalTag => ascii.decode(take(byte())),
    _hadithTag => 'hadith-${number()}',
    _hadithPartTag => 'hadith-${number()}-${number()}',
    _quranTag => 'quran-${number()}-${number()}',
    _morningEveningTag =>
      'morning-evening-${number().toString().padLeft(3, '0')}',
    _ => throw const FormatException(),
  };
}

/// CRC-32 as used by zip, in four bytes. The codes of a khatma end with it too.
Uint8List codeChecksum(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc ^= byte;
    for (var i = 0; i < 8; i++) {
      crc = crc & 1 == 1 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return (ByteData(4)..setUint32(0, crc ^ 0xFFFFFFFF)).buffer.asUint8List();
}
