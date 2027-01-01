/// The round picture beside a reciter: the one the owner's server names, else
/// the one the app carries (assets/reciters, with their licences), else the
/// initial of the name.
library;

import 'dart:typed_data';

import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/library_cache.dart';
import 'package:adhkari/features/online_library/library_repository.dart';
import 'package:adhkari/features/remote/remote_state.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The reciters whose picture is part of the app, by their number. Each has a
/// row in assets/reciters/sources.json; a test keeps the three in step.
const bundledReciterPictures = {
  30, 31, 51, 54, 62, 86, 92, 102, 112, 121, 123, 125, 217, //
};

/// A media file of the server is named by its hash.
final _mediaName = RegExp(r'^([0-9a-f]{64})\.(jpg|png|webp)$');

/// The picture of the reciter [reciter], or null without one that can be had.
final reciterPictureProvider = FutureProvider.family<Uint8List?, int>((
  ref,
  reciter,
) async {
  final address = ref.watch(
    remoteAppProvider.select((s) => s.app.reciters[reciter]),
  );
  final base = ref.watch(libraryBaseProvider);
  final transport = ref.watch(libraryTransportProvider);
  if (address == null || base == null || transport == null) return null;
  final url = Uri.tryParse(address);
  if (url == null || !isLibraryUrl(base, url) || url.pathSegments.isEmpty) {
    return null;
  }
  final hash = _mediaName.firstMatch(url.pathSegments.last)?[1];
  if (hash == null) return null;
  final cache = await ref.watch(libraryCacheProvider.future);
  final kept = cache.read('media:$hash');
  if (kept != null) return kept;
  try {
    final bytes = (await transport.get(url, maxBytes: libraryMaxImage)).body;
    if (bytes == null || '${sha256.convert(bytes)}' != hash) return null;
    cache.write('media:$hash', bytes);
    return bytes;
  } on LibraryException {
    return null;
  }
}, retry: (_, _) => null);

class ReciterAvatar extends ConsumerWidget {
  const ReciterAvatar({
    required this.reciter,
    required this.name,
    this.size = 44,
    this.chosen = false,
    super.key,
  });

  final int reciter;
  final String name;

  final double size;

  /// A gold ring, around the chosen one.
  final bool chosen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final picture = ref.watch(reciterPictureProvider(reciter)).value;
    final initial = Center(
      child: Text(
        name.characters.first,
        textScaler: TextScaler.noScaling,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: colors.gold),
      ),
    );
    final width = (size * MediaQuery.devicePixelRatioOf(context)).round();
    final bundled = !bundledReciterPictures.contains(reciter)
        ? initial
        : Image.asset(
            'assets/reciters/$reciter.webp',
            fit: BoxFit.cover,
            cacheWidth: width,
            errorBuilder: (_, _, _) => initial,
          );
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.gold.withValues(alpha: 0.12),
        ),
        foregroundDecoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: chosen ? colors.gold : colors.border,
            width: chosen ? 2.5 : 1,
          ),
        ),
        child: picture == null
            ? bundled
            : Image.memory(
                picture,
                fit: BoxFit.cover,
                cacheWidth: width,
                errorBuilder: (_, _, _) => bundled,
              ),
      ),
    );
  }
}
