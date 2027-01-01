import 'dart:math';
import 'dart:typed_data';

import 'package:adhkari/core/host.dart';
import 'package:adhkari/features/stats/usage_counts.dart';
import 'package:adhkari/app/back_fallback.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/online_library/library_share.dart';
import 'package:adhkari/features/online_library/library_state.dart';
import 'package:adhkari/features/online_library/library_widgets.dart';
import 'package:adhkari/features/online_library/online_library_screen.dart';
import 'package:adhkari/features/online_library/report_sheet.dart';
import 'package:adhkari/features/share/picture_sender.dart';
import 'package:adhkari/features/share/share_targets.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// One picture or one article. [known] is what the list already had of it.
class LibraryItemScreen extends ConsumerWidget {
  const LibraryItemScreen(this.id, {this.known, super.key});

  final String id;
  final LibraryItem? known;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final known = this.known;
    // A picture needs nothing more than the list told.
    if (known != null && known.kind == LibraryKind.image) {
      return _PictureView(known);
    }
    final loaded = ref.watch(libraryItemProvider(id));
    final item = loaded.value;
    if (item != null && !loaded.hasError) {
      return item.kind == LibraryKind.image
          ? _PictureView(item)
          : _ArticleView(item);
    }
    final problem = switch (loaded.error) {
      final LibraryException e => e.problem,
      null => null,
      _ => LibraryProblem.server,
    };
    return BackFallback(
      location: AppRoutes.onlineLibrary,
      title: l10n.olibTitle,
      body: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.screenMargin,
        ),
        children: [
          LibraryNotice(
            switch (problem) {
              null => l10n.olibLoading,
              LibraryProblem.offline => l10n.olibOffline,
              LibraryProblem.notFound => l10n.olibNotFound,
              LibraryProblem.tooOld => l10n.olibTooOld,
              LibraryProblem.server => l10n.olibError,
            },
            icon: problem == null ? AppIcons.busy : AppIcons.info,
            action:
                problem == LibraryProblem.offline ||
                    problem == LibraryProblem.server
                ? OutlinedButton.icon(
                    onPressed: () => ref.invalidate(libraryItemProvider(id)),
                    icon: const Icon(AppIcons.refresh),
                    label: Text(l10n.olibRetry),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

/// The source, always in sight, and where to read more.
class _Source extends ConsumerWidget {
  const _Source(this.item, {this.center = false});

  final LibraryItem item;
  final bool center;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final align = center ? TextAlign.center : TextAlign.start;
    final link = item.sourceUrl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (item.source.isNotEmpty)
          Text(
            l10n.olibSource(item.source),
            textAlign: align,
            style: theme.bodyMedium?.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
        if (item.reviewedBy.isNotEmpty)
          Text(
            l10n.olibReviewedBy(item.reviewedBy),
            textAlign: align,
            style: theme.bodySmall,
          ),
        if (link != null)
          Align(
            alignment: center
                ? Alignment.center
                : AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () =>
                  ref.read(platformProvider).openLink('$link').ignore(),
              icon: const Icon(AppIcons.sources, size: AppIconSize.inline),
              label: Text(l10n.olibOpenSource),
            ),
          ),
        // The stores ask for this where people's own words are shown.
        Align(
          alignment: center
              ? Alignment.center
              : AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => showReportSheet(context, item.id),
            icon: const Icon(AppIcons.report, size: AppIconSize.inline),
            label: Text(l10n.olibReport),
          ),
        ),
      ],
    );
  }
}

/// The picture on the whole screen, with zoom, and the ways to send it.
class _PictureView extends ConsumerStatefulWidget {
  const _PictureView(this.item);

  final LibraryItem item;

  @override
  ConsumerState<_PictureView> createState() => _PictureViewState();
}

class _PictureViewState extends ConsumerState<_PictureView> with PictureSender {
  LibraryImage get _image => widget.item.image!;

  @override
  String? get sharedId => librarySharedId(widget.item.id);

  @override
  List<Widget> picturesToSend() => const [];

  /// The picture is already a file: nothing has to be drawn.
  @override
  Future<List<Uint8List>> pngsToSend() async {
    final bytes = await ref.read(libraryImageProvider(_image).future);
    if (bytes == null) throw const LibraryException(LibraryProblem.offline);
    return [await libraryPng(bytes, _image)];
  }

  @override
  bool get sendsTextWithPictures => true;

  @override
  String textToSend() =>
      libraryImageText(widget.item, AppLocalizations.of(context));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final item = widget.item;
    final bytes = ref.watch(libraryImageProvider(_image));
    final ready = bytes.value != null && !busy;
    final screen = MediaQuery.sizeOf(context);
    final large = MediaQuery.textScalerOf(context).scale(14) > 14 * 1.3;
    final whatsApp = [
      for (final package in whatsAppPackages)
        ref.watch(appIconProvider(package)).value,
    ].nonNulls.firstOrNull;

    final picture = bytes.value != null
        ? Semantics(
            image: true,
            label: item.title,
            child: InteractiveViewer(
              maxScale: 5,
              child: LibraryPicture(
                _image,
                fit: BoxFit.contain,
                zoomable: true,
              ),
            ),
          )
        : LibraryNotice(
            bytes.isLoading ? l10n.olibLoading : l10n.olibPictureFailed,
            icon: bytes.isLoading ? AppIcons.busy : AppIcons.image,
            action: bytes.isLoading
                ? null
                : OutlinedButton(
                    onPressed: () =>
                        ref.invalidate(libraryImageProvider(_image)),
                    child: Text(l10n.olibRetry),
                  ),
          );

    final saveButton = OutlinedButton.icon(
      onPressed: ready ? save : null,
      icon: const Icon(AppIcons.savePicture),
      label: Text(l10n.shareSave, textAlign: TextAlign.center),
    );
    final otherButton = OutlinedButton.icon(
      onPressed: ready ? sendPictures : null,
      icon: const Icon(AppIcons.moreApps),
      label: Text(l10n.shareOtherApps, textAlign: TextAlign.center),
    );
    final panel = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenMargin,
        12,
        AppSpacing.screenMargin,
        16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: ServerText(
              item.title,
              style: theme.titleMedium,
              textAlign: TextAlign.center,
            ),
          ),
          _Source(item, center: true),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: ready
                ? () => sendPictures(package: isIOS ? null : whatsAppPackage)
                : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
            ),
            icon: whatsApp == null
                ? const Icon(AppIcons.send)
                : Image.memory(
                    whatsApp,
                    width: 32,
                    height: 32,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => const Icon(AppIcons.send),
                  ),
            label: Text(
              busy
                  ? l10n.sharePreparing
                  : isIOS
                  ? l10n.shareNow
                  : l10n.shareWhatsApp,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSpacing.unit),
          if (isIOS)
            saveButton
          else if (large) ...[
            otherButton,
            const SizedBox(height: AppSpacing.unit),
            saveButton,
          ] else
            Row(
              children: [
                Expanded(child: otherButton),
                const SizedBox(width: AppSpacing.unit),
                Expanded(child: saveButton),
              ],
            ),
          ?said,
        ],
      ),
    );

    return BackFallback(
      location: AppRoutes.onlineLibrary,
      title: l10n.olibTitle,
      body: SafeArea(
        top: false,
        // With large text or a short screen everything scrolls together.
        child: large || screen.height < 640
            ? ListView(
                children: [
                  SizedBox(
                    height: max(220, screen.height * 0.45),
                    child: picture,
                  ),
                  panel,
                ],
              )
            : Column(
                children: [
                  Expanded(child: picture),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: screen.height * 0.55,
                    ),
                    child: SingleChildScrollView(child: panel),
                  ),
                ],
              ),
      ),
    );
  }
}

/// The reading page of an article.
class _ArticleView extends ConsumerStatefulWidget {
  const _ArticleView(this.item);

  final LibraryItem item;

  @override
  ConsumerState<_ArticleView> createState() => _ArticleViewState();
}

class _ArticleViewState extends ConsumerState<_ArticleView> with PictureSender {
  @override
  String? get sharedId => librarySharedId(widget.item.id);

  @override
  List<Widget> picturesToSend() => const [];

  @override
  bool get sendsTextWithPictures => true;

  @override
  String textToSend() =>
      libraryArticleText(widget.item, AppLocalizations.of(context));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final item = widget.item;
    final size = ref.watch(settingsProvider.select((s) => s.readingFontSize));
    final cover = item.image;
    return BackFallback(
      location: AppRoutes.onlineLibrary,
      title: l10n.olibTitle,
      body: ListView(
        padding: EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screenMargin,
          AppSpacing.unit,
          AppSpacing.screenMargin,
          32 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          if (cover != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.large),
              child: AspectRatio(
                aspectRatio: cover.aspect.clamp(0.8, 2.2),
                child: LibraryPicture(cover),
              ),
            ),
            const SizedBox(height: 16),
          ],
          Semantics(
            header: true,
            child: ServerText(item.title, style: theme.headlineSmall),
          ),
          const SizedBox(height: 12),
          const GoldDivider(),
          for (final block in item.body) _Block(block, size),
          const SizedBox(height: 24),
          _Source(item),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: busy ? null : sendText,
            icon: const Icon(AppIcons.share),
            label: Text(l10n.olibShare),
          ),
          ?said,
        ],
      ),
    );
  }
}

/// One part of an article. [size] is the reading size of the settings, which
/// is that of the dhikr in Amiri; the plain text is smaller to match it.
class _Block extends StatelessWidget {
  const _Block(this.block, this.size);

  final LibraryBlock block;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final body = theme.bodyLarge?.copyWith(fontSize: size * 0.72, height: 1.8);
    final direction = libraryDirection(block.text);
    final source = block.source == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              l10n.olibSource(block.source!),
              textAlign: TextAlign.center,
              style: theme.bodySmall,
            ),
          );
    final content = switch (block.kind) {
      LibraryBlockKind.heading => Semantics(
        header: true,
        child: ServerText(
          block.text,
          style: theme.titleLarge?.copyWith(color: colors.gold),
        ),
      ),
      LibraryBlockKind.paragraph => ServerText(block.text, style: body),
      LibraryBlockKind.listItem => Directionality(
        textDirection: direction,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsetsDirectional.only(
                top: MediaQuery.textScalerOf(context).scale(size * 0.6),
                end: 12,
              ),
              child: ExcludeSemantics(
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: colors.goldBright,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
            Expanded(child: ServerText(block.text, style: body)),
          ],
        ),
      ),
      LibraryBlockKind.quote => AppCard(
        child: ServerText(
          block.text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppFonts.dhikr,
            fontSize: size,
            height: 1.9,
            color: colors.text,
          ),
        ),
      ),
    };
    return Padding(
      padding: EdgeInsets.only(
        top: block.kind == LibraryBlockKind.heading ? 24 : 14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [content, ?source],
      ),
    );
  }
}
