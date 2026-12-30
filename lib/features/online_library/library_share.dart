import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';

/// The text that goes with a picture: its title, its source, then the app and
/// its link.
String libraryImageText(
  LibraryItem item,
  AppLocalizations l10n, {
  String? link,
}) => [
  item.title,
  if (item.source.isNotEmpty) l10n.olibSource(item.source),
  '',
  l10n.shareAppName,
  ?link,
].join('\n');

/// The whole article as text, every word as the server sent it, each quote
/// with its source.
String libraryArticleText(
  LibraryItem item,
  AppLocalizations l10n, {
  String? link,
}) => [
  item.title,
  for (final block in item.body) ...[
    '',
    block.text,
    if (block.source case final source?) l10n.olibSource(source),
  ],
  if (item.source.isNotEmpty) ...['', l10n.olibSource(item.source)],
  ?item.sourceUrl?.toString(),
  '',
  l10n.shareAppName,
  ?link,
].join('\n');

/// The longest side of a picture that is handed to other apps.
const _maxSide = 2160;

/// Pictures are handed over as PNG files; the server may send WebP or JPEG.
Future<Uint8List> libraryPng(Uint8List bytes, LibraryImage image) async {
  const magic = [0x89, 0x50, 0x4e, 0x47];
  if (bytes.length > 4 &&
      [for (var i = 0; i < 4; i++) bytes[i] == magic[i]]
          .every((same) => same)) {
    return bytes;
  }
  final wide = image.width >= image.height;
  final large = image.width > _maxSide || image.height > _maxSide;
  final codec = await ui.instantiateImageCodec(
    bytes,
    targetWidth: large && wide ? _maxSide : null,
    targetHeight: large && !wide ? _maxSide : null,
  );
  final frame = await codec.getNextFrame();
  try {
    final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    frame.image.dispose();
    codec.dispose();
  }
}
