import 'dart:async';
import 'dart:ui' as ui;

import 'package:adhkari/core/host.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/features/online_library/library_repository.dart';
import 'package:adhkari/features/stats/usage_counts.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/share/share_card.dart';
import 'package:adhkari/features/share/share_targets.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What every share sheet does: choosing a look and a size, drawing the
/// pictures and sending them.

Future<void> showShareModal(BuildContext context, Widget sheet) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => sheet,
    );

/// The icon of an installed app, asked of Android once and kept.
final appIconProvider = FutureProvider.family<Uint8List?, String>((
  ref,
  package,
) async {
  try {
    return await ref.watch(platformProvider).appIcon(package);
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
});

/// The look that was picked, or the first one.
ShareLook chosenLook(AppSettings settings) =>
    ShareLook.values.asNameMap()[settings.share.look] ?? ShareLook.values.first;

String shareLookName(AppLocalizations l10n, ShareLook look) => switch (look) {
  ShareLook.midnight => l10n.shareLookMidnight,
  ShareLook.ivory => l10n.shareLookIvory,
  ShareLook.sage => l10n.lookNewSage,
  ShareLook.emerald => l10n.shareLookEmerald,
  ShareLook.plain => l10n.shareLookPlain,
  ShareLook.maroon => l10n.shareLookMaroon,
  ShareLook.dusk => l10n.shareLookDusk,
  ShareLook.sand => l10n.shareLookSand,
};

enum _Message {
  noWhatsApp,
  appMissing,
  imageFailed,
  textFailed,
  saved,
  saveFailed,
  copied,
  wordsCopied,
}

/// The sending half of a share sheet. The sheet says what the pictures and the
/// text are; [offScreen] has to be in its tree while they are drawn.
mixin PictureSender<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  final _boundary = GlobalKey();

  /// Set while something is being sent, so that a second tap sends nothing.
  bool busy = false;
  _Message? _message;

  /// The picture that is being drawn off screen, and which of how many.
  ({Widget picture, int number, int of})? _drawing;
  Set<String> _installed = const {};

  /// The pictures to send, in order, each at its full size.
  List<Widget> picturesToSend();

  /// The text that is sent without a picture, or copied.
  String textToSend();

  /// Whether that text goes next to the pictures too.
  bool get sendsTextWithPictures;

  @override
  void initState() {
    super.initState();
    unawaited(_findApps());
  }

  Future<void> _findApps() async {
    try {
      final installed = await ref.read(platformProvider).installedPackages([
        ...whatsAppPackages,
        for (final target in ShareTarget.values) ...target.packages,
      ]);
      if (mounted) setState(() => _installed = installed);
    } on PlatformException {
      // The sheet still has "more apps".
    } on MissingPluginException {
      // As above.
    }
  }

  /// Called after something was really handed over.
  void onSent() {}

  /// What stands right under the main button, or null.
  Widget? get underMainButton => null;

  /// Under which name it is counted, or null not to count it.
  String? get sharedId => null;

  /// Forgets what was said after the last thing that was sent.
  void clearMessage() => _message = null;

  Future<void> _run(Future<_Message?> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      _message = null;
    });
    _Message? message;
    try {
      message = await action();
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          _drawing = null;
          _message = message;
        });
      }
    }
  }

  /// The pictures as PNG files. A screen that has them already overrides this.
  @protected
  Future<List<Uint8List>> pngsToSend() => _draw();

  /// Draws the pictures one at a time, off screen, at their full size.
  Future<List<Uint8List>> _draw() async {
    final pictures = picturesToSend();
    final pngs = <Uint8List>[];
    for (final (i, picture) in pictures.indexed) {
      if (!mounted) break;
      setState(
        () => _drawing = (picture: picture, number: i + 1, of: pictures.length),
      );
      await WidgetsBinding.instance.endOfFrame;
      // The sheet was closed while it was drawing.
      if (!mounted) break;
      final boundary =
          _boundary.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      final image = await boundary.toImage();
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        pngs.add(data!.buffer.asUint8List());
      } finally {
        image.dispose();
      }
    }
    return pngs;
  }

  Future<_Message?> _reporting(
    Future<_Message?> Function() action,
    _Message onError,
  ) async {
    try {
      return await action();
    } catch (e, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: e, stack: stack, library: 'share'),
      );
      return onError;
    }
  }

  /// Counts it, and whoever shares by themselves hears the quiet suggestion
  /// again.
  void noteShared(String how) {
    onSent();
    if (sharedId case final id?) {
      final db = ref.read(databaseProvider);
      final transport = ref.read(libraryTransportProvider);
      final base = ref.read(libraryBaseProvider);
      unawaited(() async {
        await noteShare(db, id, how);
        if (transport != null && base != null) {
          await sendCounts(db, transport, base);
        }
      }());
    }
    final day = ref.read(todayProvider);
    unawaited(
      ref
          .read(settingsProvider.notifier)
          .change(
            (s) => s.copyWith(
              sendOffer: s.sendOffer.shared(),
              shareStats: s.shareStats.sharedOn(day),
            ),
          ),
    );
  }

  Future<void> sendPictures({String? package}) => _run(
    () => _reporting(() async {
      final platform = ref.read(platformProvider);
      final text = sendsTextWithPictures ? textToSend() : null;
      final pngs = await pngsToSend();
      if (!mounted) return null;
      // Only WhatsApp and Telegram are counted on to keep the words beside
      // one picture. Anywhere else they may be dropped, so they also wait in
      // the clipboard to be pasted, and the sheet says so.
      final copy =
          text != null &&
          (isIOS || pngs.length > 1 || !_takesCaption.contains(package));
      if (copy) await Clipboard.setData(ClipboardData(text: text));
      var result = await platform.shareImages(
        pngs,
        package: package,
        text: text,
      );
      final missing = result == ImageShare.notInstalled;
      if (missing) result = await platform.shareImages(pngs, text: text);
      if (result != ImageShare.opened) return _Message.imageFailed;
      noteShared(missing ? 'other' : _appName(package));
      if (!missing) return copy ? _Message.wordsCopied : null;
      return package == whatsAppPackage
          ? _Message.noWhatsApp
          : _Message.appMissing;
    }, _Message.imageFailed),
  );

  static const _takesCaption = [
    ...whatsAppPackages,
    'org.telegram.messenger',
    'org.telegram.messenger.web',
  ];

  /// How a picture sent to [package] is counted.
  static String _appName(String? package) {
    if (whatsAppPackages.contains(package)) return 'whatsapp';
    for (final target in ShareTarget.values) {
      if (target.packages.contains(package)) return target.name;
    }
    return 'other';
  }

  Future<void> save() => _run(
    () => _reporting(() async {
      final platform = ref.read(platformProvider);
      final stamp = ref.read(clockProvider)().millisecondsSinceEpoch;
      final pngs = await pngsToSend();
      if (!mounted) return null;
      for (final (i, png) in pngs.indexed) {
        switch (await platform.saveImage(png, 'adhkari-$stamp-${i + 1}.png')) {
          case ImageSave.saved:
            break;
          case ImageSave.cancelled:
            // The user closed the picker: nothing more is asked for.
            return null;
          case ImageSave.failed:
            return _Message.saveFailed;
        }
      }
      noteShared('save');
      return _Message.saved;
    }, _Message.saveFailed),
  );

  Future<void> sendText() => _run(
    () => _reporting(() async {
      final opened = await ref.read(platformProvider).shareText(textToSend());
      if (!opened) return _Message.textFailed;
      noteShared('text');
      return null;
    }, _Message.textFailed),
  );

  Future<void> copyText() => _run(
    () => _reporting(() async {
      await Clipboard.setData(ClipboardData(text: textToSend()));
      noteShared('copy');
      return _Message.copied;
    }, _Message.textFailed),
  );

  /// Where the pictures are drawn, or null while none is.
  Widget? get offScreen {
    final drawing = _drawing;
    if (drawing == null) return null;
    // Painted, but outside every box that could be seen.
    return Positioned(
      left: 0,
      top: 0,
      width: 0,
      height: 0,
      child: ExcludeSemantics(
        child: ClipRect(
          child: OverflowBox(
            alignment: Alignment.topLeft,
            minWidth: shareWidth,
            maxWidth: shareWidth,
            minHeight: 0,
            maxHeight: double.infinity,
            child: RepaintBoundary(
              key: _boundary,
              child: MediaQuery(
                data: const MediaQueryData(),
                child: drawing.picture,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// What became of the last thing that was sent, or null.
  Widget? get said {
    final l10n = AppLocalizations.of(context);
    final message = switch (_message) {
      _Message.noWhatsApp => l10n.shareNoWhatsApp,
      _Message.appMissing => l10n.shareAppMissing,
      _Message.imageFailed => l10n.shareImageFailed,
      _Message.textFailed => l10n.shareFailed,
      _Message.saved => l10n.shareSaved,
      _Message.saveFailed => l10n.shareSaveFailed,
      _Message.copied => l10n.copied,
      _Message.wordsCopied => l10n.shareWordsCopied,
      null => null,
    };
    if (message == null) return null;
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }

  /// The real icon of the first installed one of [packages], or null.
  Uint8List? _iconOf(List<String> packages) {
    final package = packages.where(_installed.contains).firstOrNull;
    return package == null ? null : ref.watch(appIconProvider(package)).value;
  }

  /// WhatsApp first and largest, then the other apps with their own icons, and
  /// below them saving and the text. To be called while building.
  List<Widget> get sendChoices {
    final l10n = AppLocalizations.of(context);
    final settings = ref.read(settingsProvider);
    final drawing = _drawing;
    final busyLabel = drawing != null && drawing.of > 1
        ? l10n.sharePreparingPage(
            settings.number(drawing.number),
            settings.number(drawing.of),
          )
        : l10n.sharePreparing;
    final whatsApp = _iconOf(whatsAppPackages);
    final apps = <_App>[
      for (final target in ShareTarget.values)
        if (target.packages.where(_installed.contains).firstOrNull
            case final package?)
          (
            image: _iconOf([package]),
            icon: target.icon,
            label: target.label,
            onTap: () => sendPictures(package: package),
          ),
    ];
    final _App more = (
      image: null,
      icon: AppIcons.moreApps,
      label: l10n.shareOtherApps,
      onTap: sendPictures,
    );
    return [
      FilledButton.icon(
        onPressed: busy
            ? null
            : () => sendPictures(package: isIOS ? null : whatsAppPackage),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        icon: busy
            ? const Icon(AppIcons.busy)
            : whatsApp == null
            ? const Icon(AppIcons.send)
            : _AppImage(whatsApp, fallback: AppIcons.send, size: 32),
        label: Text(
          busy
              ? busyLabel
              : isIOS
              ? l10n.shareNow
              : l10n.shareWhatsApp,
          textAlign: TextAlign.center,
        ),
      ),
      if (!isIOS) ...[
        const SizedBox(height: 4),
        Text(
          l10n.shareWhatsAppHint,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
      ?said,
      const SizedBox(height: 8),
      if (underMainButton case final under?) ...[
        under,
        const SizedBox(height: 8),
      ],
      if (apps.isNotEmpty) ...[
        _Apps([...apps, more], enabled: !busy),
        const SizedBox(height: 8),
      ],
      _Tools([
        // Alone, it would be a row of its own for nothing.
        if (apps.isEmpty && !isIOS)
          (icon: more.icon, label: more.label, onTap: more.onTap),
        (icon: AppIcons.savePicture, label: l10n.shareSave, onTap: save),
        (icon: AppIcons.copy, label: l10n.shareCopy, onTap: copyText),
        (icon: AppIcons.text, label: l10n.shareTextOnly, onTap: sendText),
      ], enabled: !busy),
    ];
  }
}

/// The title of a share sheet and what follows it, with room around them.
class ShareSheetBody extends StatelessWidget {
  const ShareSheetBody({
    required this.title,
    required this.children,
    this.offScreen,
    super.key,
  });

  final String title;
  final List<Widget> children;
  final Widget? offScreen;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Stack(
      children: [
        ?offScreen,
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.screenMargin,
            0,
            AppSpacing.screenMargin,
            24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 12),
              ...children,
            ],
          ),
        ),
      ],
    ),
  );
}

/// The two sizes, and whatever else stands on their line.
class ShareFormatChips extends StatelessWidget {
  const ShareFormatChips({
    required this.format,
    required this.onSelected,
    this.storyFits = true,
    this.trailing,
    super.key,
  });

  final ShareFormat format;

  /// Null while something is being sent.
  final ValueChanged<ShareFormat>? onSelected;
  final bool storyFits;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget chip(String label, ShareFormat value, {bool enabled = true}) =>
        ChoiceChip(
          label: Text(label),
          selected: format == value,
          materialTapTargetSize: MaterialTapTargetSize.padded,
          onSelected: !enabled || onSelected == null
              ? null
              : (_) => onSelected!(value),
        );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.shareFormat,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.unit,
        children: [
          chip(l10n.shareStory, ShareFormat.story, enabled: storyFits),
          chip(l10n.sharePost, ShareFormat.post),
          ?trailing,
        ],
      ),
    );
  }
}

/// The preview: one page for each look, with the neighbours peeking in, and the
/// name of the look between the previous and next buttons under it.
class LookCarousel extends StatefulWidget {
  const LookCarousel({
    required this.look,
    required this.onSelected,
    required this.picture,
    required this.height,
    required this.aspect,
    required this.semanticsValue,
    this.between,
    super.key,
  });

  final ShareLook look;
  final ValueChanged<ShareLook> onSelected;

  /// The picture in one look, drawn at its full size.
  final Widget Function(ShareLook look) picture;
  final double height;

  /// The width of the picture for each unit of its height.
  final double aspect;

  /// What a screen reader hears the picture says.
  final String semanticsValue;

  /// Between the preview and the name of the look.
  final Widget? between;

  @override
  State<LookCarousel> createState() => _LookCarouselState();
}

class _LookCarouselState extends State<LookCarousel> {
  PageController? _pager;
  double _fraction = 0;

  @override
  void dispose() {
    _pager?.dispose();
    super.dispose();
  }

  void _turnTo(int look) {
    final pager = _pager;
    if (pager == null || look < 0 || look >= ShareLook.values.length) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      pager.jumpToPage(look);
    } else {
      unawaited(
        pager.animateToPage(
          look,
          duration: AppMotion.slow,
          curve: AppMotion.curve,
        ),
      );
    }
  }

  PageController _controller(double fraction, int look) {
    if (_pager == null || (fraction - _fraction).abs() > 0.001) {
      final old = _pager;
      if (old != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
      _fraction = fraction;
      _pager = PageController(initialPage: look, viewportFraction: fraction);
    }
    return _pager!;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final at = ShareLook.values.indexOf(widget.look);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          image: true,
          label: l10n.sharePreview,
          value: widget.semanticsValue,
          customSemanticsActions: {
            if (at > 0)
              CustomSemanticsAction(label: l10n.sharePreviousLook): () =>
                  _turnTo(at - 1),
            if (at < ShareLook.values.length - 1)
              CustomSemanticsAction(label: l10n.shareNextLook): () =>
                  _turnTo(at + 1),
          },
          child: ExcludeSemantics(
            child: SizedBox(
              height: widget.height,
              child: LayoutBuilder(
                builder: (context, box) {
                  // As wide as the picture, so that the neighbours peek in.
                  final fraction =
                      ((widget.height * widget.aspect + 20) / box.maxWidth)
                          .clamp(0.3, 0.84);
                  final controller = _controller(fraction, at);
                  return PageView.builder(
                    key: ValueKey(fraction),
                    controller: controller,
                    itemCount: ShareLook.values.length,
                    onPageChanged: (i) =>
                        widget.onSelected(ShareLook.values[i]),
                    itemBuilder: (context, i) {
                      final option = ShareLook.values[i];
                      return GestureDetector(
                        onTap: () => _turnTo(i),
                        child: AnimatedOpacity(
                          opacity: option == widget.look ? 1 : 0.55,
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : AppMotion.standard,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: ShareThumbnail(
                              widget.picture(option),
                              border: context.colors.border,
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ),
        ?widget.between,
        Row(
          children: [
            IconButton(
              onPressed: at > 0 ? () => _turnTo(at - 1) : null,
              tooltip: l10n.sharePreviousLook,
              icon: const Icon(AppIcons.previous),
            ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    liveRegion: true,
                    label: l10n.shareLook,
                    child: Text(
                      shareLookName(l10n, widget.look),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ExcludeSemantics(child: _Dots(ShareLook.values.length, at)),
                ],
              ),
            ),
            IconButton(
              onPressed: at < ShareLook.values.length - 1
                  ? () => _turnTo(at + 1)
                  : null,
              tooltip: l10n.shareNextLook,
              icon: const Icon(AppIcons.next),
            ),
          ],
        ),
      ],
    );
  }
}

/// A picture made small, with a line around it so that a pale one does not
/// melt into the sheet.
class ShareThumbnail extends StatelessWidget {
  const ShareThumbnail(
    this.picture, {
    required this.border,
    this.thick = false,
    super.key,
  });

  final Widget picture;
  final Color border;
  final bool thick;

  @override
  Widget build(BuildContext context) => Center(
    child: FittedBox(
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border.all(color: border, width: thick ? 40 : 4),
        ),
        child: RepaintBoundary(
          child: MediaQuery(data: const MediaQueryData(), child: picture),
        ),
      ),
    ),
  );
}

/// Which look of how many. The name above the dots says it in words.
class _Dots extends StatelessWidget {
  const _Dots(this.count, this.selected);

  final int count;
  final int selected;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < count; i++)
        Container(
          width: i == selected ? 18 : 6,
          height: 6,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: ShapeDecoration(
            color: i == selected ? context.colors.gold : context.colors.border,
            shape: const StadiumBorder(),
          ),
        ),
    ],
  );
}

typedef _App = ({
  Uint8List? image,
  IconData icon,
  String label,
  VoidCallback onTap,
});

typedef _Tool = ({IconData icon, String label, VoidCallback onTap});

/// The side of the icon of an app in the sheet.
const double _appIconSide = 48;

/// The icon Android gave, or the neutral one if it cannot be drawn.
class _AppImage extends StatelessWidget {
  const _AppImage(this.png, {required this.fallback, required this.size});

  final Uint8List png;
  final IconData fallback;
  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * 0.25),
    child: Image.memory(
      png,
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) =>
          SizedBox.square(dimension: size, child: Icon(fallback)),
    ),
  );
}

/// The apps in a row of icons with their names under them, in columns of equal
/// width.
class _Apps extends StatelessWidget {
  const _Apps(this.apps, {required this.enabled});

  final List<_App> apps;
  final bool enabled;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gap = 4.0;
      // A name must not break inside a word: large text takes wider columns.
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final columns = ((box.maxWidth + gap) / (68 * scale + gap)).floor().clamp(
        1,
        5,
      );
      final width = (box.maxWidth - (columns - 1) * gap) / columns;
      final colors = context.colors;
      final theme = Theme.of(context).textTheme;
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final app in apps)
            SizedBox(
              width: width.floorToDouble(),
              child: Semantics(
                button: true,
                enabled: enabled,
                child: InkWell(
                  onTap: enabled ? app.onTap : null,
                  borderRadius: BorderRadius.circular(AppRadius.small),
                  child: Opacity(
                    opacity: enabled ? 1 : 0.4,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (app.image case final png?)
                            _AppImage(
                              png,
                              fallback: app.icon,
                              size: _appIconSide,
                            )
                          else
                            Container(
                              width: _appIconSide,
                              height: _appIconSide,
                              decoration: ShapeDecoration(
                                color: colors.surface,
                                shape: CircleBorder(
                                  side: BorderSide(color: colors.border),
                                ),
                              ),
                              child: Icon(app.icon, color: colors.gold),
                            ),
                          const SizedBox(height: 4),
                          Text(
                            app.label,
                            textAlign: TextAlign.center,
                            style: theme.bodySmall?.copyWith(
                              color: colors.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// Saving and the text: quiet buttons side by side, or under one another
/// with large text.
class _Tools extends StatelessWidget {
  const _Tools(this.tools, {required this.enabled});

  final List<_Tool> tools;
  final bool enabled;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final columns = scale > 1.3
          ? 1
          : box.maxWidth < 340 && tools.length > 3
          ? 2
          : tools.length;
      final width = (box.maxWidth - (columns - 1) * AppSpacing.unit) / columns;
      final colors = context.colors;
      final theme = Theme.of(context).textTheme;
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: AppSpacing.unit,
        runSpacing: AppSpacing.unit,
        children: [
          for (final tool in tools)
            SizedBox(
              width: width.floorToDouble(),
              child: OutlinedButton(
                onPressed: enabled ? tool.onTap : null,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(AppSpacing.minTouchTarget, 56),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  foregroundColor: colors.text,
                  side: BorderSide(color: colors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.small),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      tool.icon,
                      size: AppIconSize.inline,
                      color: colors.gold,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tool.label,
                      textAlign: TextAlign.center,
                      style: theme.labelMedium,
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}
