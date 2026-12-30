import 'dart:math';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/features/online_library/library_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The direction of a text from the server: that of its first letter.
TextDirection libraryDirection(String text) {
  final letter = RegExp(r'[A-Za-z\u0590-\u08FF\uFB1D-\uFEFC]').firstMatch(text);
  return letter != null && letter[0]!.codeUnitAt(0) < 0x80
      ? TextDirection.ltr
      : TextDirection.rtl;
}

/// A text from the server, as it is, in its own direction.
class ServerText extends StatelessWidget {
  const ServerText(
    this.text, {
    this.style,
    this.maxLines,
    this.textAlign,
    super.key,
  });

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textDirection: libraryDirection(text),
    textAlign: textAlign,
    maxLines: maxLines,
    overflow: maxLines == null ? null : TextOverflow.ellipsis,
    style: style,
  );
}

void openLibraryItem(BuildContext context, LibraryItem item) =>
    context.push(AppRoutes.onlineItem(item.id), extra: item);

/// A picture of the server, with a quiet tile in its place while it loads or
/// when it cannot be had. It fills the room it is given.
class LibraryPicture extends ConsumerWidget {
  const LibraryPicture(
    this.image, {
    this.fit = BoxFit.cover,
    this.zoomable = false,
    super.key,
  });

  final LibraryImage image;
  final BoxFit fit;

  /// Kept sharp enough to be looked at closely.
  final bool zoomable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final bytes = ref.watch(libraryImageProvider(image));
    Widget mark(bool failed) => ColoredBox(
      color: colors.backgroundAlt,
      child: Center(
        child: failed
            ? Icon(AppIcons.image, color: colors.textMuted)
            : const SizedBox.shrink(),
      ),
    );
    final data = bytes.value;
    if (data == null) return mark(!bytes.isLoading);
    return LayoutBuilder(
      builder: (context, box) => Image.memory(
        data,
        fit: fit,
        width: box.maxWidth,
        height: box.maxHeight,
        // No sharper than the screen shows, which saves memory.
        cacheWidth: zoomable
            ? min(image.width, 2160)
            : (box.maxWidth.clamp(1, 1200) *
                      MediaQuery.devicePixelRatioOf(context))
                  .round()
                  .clamp(1, image.width),
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => mark(true),
      ),
    );
  }
}

/// An article in a list: its cover when it has one, the title and the start.
class ArticleRow extends StatelessWidget {
  const ArticleRow(this.item, {super.key});

  final LibraryItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final cover = item.preview;
    // The words get the whole width when they are large or the phone narrow.
    final narrow =
        MediaQuery.textScalerOf(context).scale(14) / 14 > 1.3 &&
        MediaQuery.sizeOf(context).width < 480;
    final side = narrow ? null : 76.0;
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ServerText(item.title, style: theme.titleMedium, maxLines: 3),
        if (item.summary.isNotEmpty) ...[
          const SizedBox(height: 4),
          ServerText(item.summary, style: theme.bodySmall, maxLines: 2),
        ],
      ],
    );
    return AppCard(
      padding: const EdgeInsetsDirectional.all(12),
      onTap: () => openLibraryItem(context, item),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (side != null) ...[
            if (cover == null)
              const IconTile(AppIcons.text, size: 76)
            else
              ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.small),
                  child: SizedBox.square(
                    dimension: side,
                    child: LibraryPicture(cover),
                  ),
                ),
              ),
            const SizedBox(width: 12),
          ],
          Expanded(child: words),
        ],
      ),
    );
  }
}
