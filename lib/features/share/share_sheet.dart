import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/my_wird.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_actions.dart';
import 'package:adhkari/features/dhikr/share_text.dart';
import 'package:adhkari/features/share/share_card.dart';
import 'package:adhkari/features/share/share_targets.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

export 'package:adhkari/features/share/share_targets.dart' show whatsAppPackage;

/// The virtue is shown without being asked for while the Status that holds it
/// still reads at this size.
const double _virtueComfortSize = 48;

/// The words of the picture of [dhikr], with what the user chose to show. The
/// picture is Arabic in both languages; who recorded it, the occasion and the
/// virtue follow the language of the app, like the shared text, and an English
/// reader also gets the translation. [times] is the user's own number of times
/// in their wird.
ShareCardData shareCardData(Dhikr dhikr, AppSettings settings, {int? times}) {
  final arabic = lookupAppLocalizations(const Locale('ar'));
  final prefs = settings.share;
  final english = settings.language == AppLanguage.english
      ? dhikr.english
      : null;
  String counted(int n) => arabic.times(n, formatNumber(n, eastern: true));
  final virtue = english?.virtue ?? dhikr.shownVirtue;
  final data = ShareCardData(
    dhikr: dhikr,
    appName: prefs.appName ? arabic.appTitle : null,
    attribution: attributionOf(
      dhikr,
      source: prefs.source ? english?.source ?? dhikr.source : null,
      grade: prefs.grade,
    ),
    occasion: prefs.occasion ? english?.occasion ?? dhikr.occasion : null,
    references: [
      if (prefs.verses)
        for (final r in dhikr.quranRefs)
          arabic.verseReference(r, (n) => formatNumber(n, eastern: true)),
    ],
    repeatLabel: !prefs.times
        ? null
        : times != null
        ? arabic.shareWirdTimes(counted(times))
        : dhikr.isCounted && dhikr.repeat > 1
        ? counted(dhikr.repeat)
        : null,
    site: switch (creditsOf(dhikr)) {
      [] => null,
      final sites => sites.join(' · '),
    },
    virtueLabel: virtue == null || isArabic(virtue)
        ? arabic.virtueLabel
        : lookupAppLocalizations(const Locale('en')).virtueLabel,
    translation: prefs.translation ? english?.text : null,
  );
  if (virtue == null || prefs.virtue == false) return data;
  final withVirtue = data.withVirtue(virtue);
  final comfortable = (storyFontSize(withVirtue) ?? 0) >= _virtueComfortSize;
  return prefs.virtue == true || comfortable ? withVirtue : data;
}

Future<void> showShareSheet(BuildContext context, Dhikr dhikr) =>
    _show(context, ShareSheet(dhikr));

/// Shares the whole wird of the user, as text or as one picture for each dhikr.
Future<void> showWirdShareSheet(BuildContext context, List<MyWirdEntry> wird) =>
    _show(context, WirdShareSheet(wird));

Future<void> _show(BuildContext context, Widget sheet) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => sheet,
    );

class ShareSheet extends StatelessWidget {
  const ShareSheet(this.dhikr, {super.key});

  final Dhikr dhikr;

  @override
  Widget build(BuildContext context) => _Sheet([(dhikr: dhikr, times: null)]);
}

class WirdShareSheet extends StatelessWidget {
  const WirdShareSheet(this.wird, {super.key});

  final List<MyWirdEntry> wird;

  @override
  Widget build(BuildContext context) => _Sheet([
    for (final e in wird) (dhikr: e.dhikr, times: e.times),
  ], wird: true);
}

/// A dhikr to be shared, with the user's number of times in their wird.
typedef _Item = ({Dhikr dhikr, int? times});

enum _Message {
  noWhatsApp,
  appMissing,
  imageFailed,
  textFailed,
  saved,
  saveFailed,
  copied,
}

/// The pictures of one size: null when a Status cannot hold them.
typedef _Plan = ({bool storyFits, List<ShareFrame> frames});

class _Sheet extends ConsumerStatefulWidget {
  const _Sheet(this.items, {this.wird = false});

  final List<_Item> items;
  final bool wird;

  @override
  ConsumerState<_Sheet> createState() => _SheetState();
}

class _SheetState extends ConsumerState<_Sheet> {
  final _boundary = GlobalKey();

  /// Set while something is being sent, so that a second tap sends nothing.
  bool _busy = false;
  _Message? _message;

  /// The picture that is being drawn off screen, and which of how many.
  ({ShareFrame frame, ShareLook look, int number, int of})? _drawing;

  /// The page of a series that the preview shows.
  int _page = 0;
  bool _options = false;
  Set<String> _installed = const {};

  PageController? _pager;
  double _fraction = 0;

  /// Planning measures every text many times, so it is done once for each
  /// kind of look, until a choice that changes the pictures is made.
  Object? _plannedFor;
  List<ShareCardData> _cards = const [];
  final _plans = <bool, _Plan>{};

  /// Too many pictures for one message: only the text is offered.
  bool get _tooMany => widget.wird && widget.items.length > maxSharePages;

  @override
  void initState() {
    super.initState();
    unawaited(_findApps());
  }

  Future<void> _findApps() async {
    try {
      final installed = await ref.read(platformProvider).installedPackages([
        for (final target in ShareTarget.values) ...target.packages,
      ]);
      if (mounted) setState(() => _installed = installed);
    } on PlatformException {
      // The sheet still has "more apps".
    } on MissingPluginException {
      // As above.
    }
  }

  @override
  void dispose() {
    _pager?.dispose();
    super.dispose();
  }

  void _prepare(AppSettings settings) {
    final share = settings.share;
    final key = (
      settings.language,
      share.format,
      share.virtue,
      share.times,
      share.occasion,
      share.source,
      share.grade,
      share.verses,
      share.translation,
      share.appName,
    );
    if (key == _plannedFor) return;
    _plannedFor = key;
    _cards = [
      for (final item in widget.items)
        shareCardData(item.dhikr, settings, times: item.times),
    ];
    _plans.clear();
  }

  _Plan _plan(ShareLook look) =>
      _plans[look.large] ??= _planFor(ref.read(settingsProvider), look.large);

  _Plan _planFor(AppSettings settings, bool large) {
    final wanted = settings.share.format;
    if (!widget.wird) {
      final data = _cards.single;
      final story = planShare(data, ShareFormat.story, large: large);
      return (
        storyFits: story != null,
        frames: wanted == ShareFormat.story && story != null
            ? story
            : planShare(data, ShareFormat.post, large: large)!,
      );
    }
    // One picture for each dhikr. One that a Status cannot hold is a post.
    final frames = [
      for (final data in _cards)
        switch (wanted == ShareFormat.story
            ? storyFontSize(data, large: large, paged: _cards.length > 1)
            : null) {
          final size? => ShareFrame(
            data,
            SharePage.whole(data),
            ShareFormat.story,
            size,
          ),
          null => planShare(data, ShareFormat.post, large: large)!.single,
        },
    ];
    return (
      storyFits: true,
      frames: frames.length == 1
          ? frames
          : [
              for (final (i, frame) in frames.indexed)
                frame.numbered(pageLabelOf(i + 1, frames.length)),
            ],
    );
  }

  ShareLook _look(AppSettings settings) =>
      ShareLook.values.asNameMap()[settings.share.look] ??
      (Theme.of(context).brightness == Brightness.dark
          ? ShareLook.midnight
          : ShareLook.ivory);

  void _remember(SharePrefs Function(SharePrefs) edit) {
    setState(() => _message = null);
    unawaited(
      ref
          .read(settingsProvider.notifier)
          .change((s) => s.copyWith(share: edit(s.share))),
    );
  }

  /// The text that is sent without a picture, or next to it. It has what the
  /// picture shows, in the language of the app.
  String _text() {
    final l10n = AppLocalizations.of(context);
    final settings = ref.read(settingsProvider);
    final prefs = settings.share;
    String counted(int n) => l10n.times(n, settings.number(n));
    return composeChosenText(
      [
        for (final (i, item) in widget.items.indexed)
          ShareTextItem(
            item.dhikr,
            occasion: _cards[i].occasion,
            translation: _cards[i].translation,
            references: [
              if (prefs.verses)
                for (final r in item.dhikr.quranRefs)
                  verseLabel(l10n, settings, r),
            ],
            attribution: _cards[i].attribution,
            times: !prefs.times
                ? null
                : switch (item.times) {
                    final own? => l10n.shareWirdTimes(counted(own)),
                    null when item.dhikr.isCounted && item.dhikr.repeat > 1 =>
                      counted(item.dhikr.repeat),
                    null => null,
                  },
            virtue: _cards[i].virtue,
            virtueLabel: _cards[i].virtueLabel,
          ),
      ],
      title: widget.wird ? l10n.myWird : null,
      appName: prefs.appName ? l10n.appTitle : null,
    );
  }

  Future<void> _run(Future<_Message?> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    _Message? message;
    try {
      message = await action();
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _drawing = null;
          _message = message;
        });
      }
    }
  }

  /// Draws the pictures one at a time, off screen, at their full size.
  Future<List<Uint8List>> _draw() async {
    final look = _look(ref.read(settingsProvider));
    final frames = _plan(look).frames;
    final pngs = <Uint8List>[];
    for (final (i, frame) in frames.indexed) {
      if (!mounted) break;
      setState(
        () => _drawing = (
          frame: frame,
          look: look,
          number: i + 1,
          of: frames.length,
        ),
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

  Future<void> _sendPictures({String? package}) => _run(
    () => _reporting(() async {
      final platform = ref.read(platformProvider);
      final text = ref.read(settingsProvider).share.withText ? _text() : null;
      final pngs = await _draw();
      if (!mounted) return null;
      var result = await platform.shareImages(
        pngs,
        package: package,
        text: text,
      );
      final missing = result == ImageShare.notInstalled;
      if (missing) result = await platform.shareImages(pngs, text: text);
      if (result != ImageShare.opened) return _Message.imageFailed;
      if (!missing) return null;
      return package == whatsAppPackage
          ? _Message.noWhatsApp
          : _Message.appMissing;
    }, _Message.imageFailed),
  );

  Future<void> _save() => _run(
    () => _reporting(() async {
      final platform = ref.read(platformProvider);
      final stamp = ref.read(clockProvider)().millisecondsSinceEpoch;
      final pngs = await _draw();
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
      return _Message.saved;
    }, _Message.saveFailed),
  );

  Future<void> _sendText() => _run(
    () => _reporting(() async {
      final opened = await ref.read(platformProvider).shareText(_text());
      return opened ? null : _Message.textFailed;
    }, _Message.textFailed),
  );

  Future<void> _copyText() => _run(
    () => _reporting(() async {
      await Clipboard.setData(ClipboardData(text: _text()));
      return _Message.copied;
    }, _Message.textFailed),
  );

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
    final settings = ref.watch(settingsProvider);
    _prepare(settings);
    final drawing = _drawing;
    final title = widget.wird
        ? l10n.shareWirdTitle
        : widget.items.single.dhikr.isCounted
        ? l10n.shareTitle
        : l10n.shareHadithTitle;

    final message = switch (_message) {
      _Message.noWhatsApp => l10n.shareNoWhatsApp,
      _Message.appMissing => l10n.shareAppMissing,
      _Message.imageFailed => l10n.shareImageFailed,
      _Message.textFailed => l10n.shareFailed,
      _Message.saved => l10n.shareSaved,
      _Message.saveFailed => l10n.shareSaveFailed,
      _Message.copied => l10n.copied,
      null => null,
    };
    final said = message == null
        ? null
        : Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit),
              child: Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          );

    return SingleChildScrollView(
      child: Stack(
        children: [
          if (drawing != null)
            // Painted, but outside every box that could be seen.
            Positioned(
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
                        child: ShareCard.of(drawing.frame, look: drawing.look),
                      ),
                    ),
                  ),
                ),
              ),
            ),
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
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                const SizedBox(height: 12),
                if (_tooMany)
                  ..._textOnly(l10n, settings, said)
                else
                  ..._pictures(l10n, settings, said),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// For a wird with more adhkar than pictures can be sent.
  List<Widget> _textOnly(
    AppLocalizations l10n,
    AppSettings settings,
    Widget? said,
  ) => [
    Text(
      l10n.shareWirdTooMany(settings.number(maxSharePages)),
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodyLarge,
    ),
    ..._choices(l10n, settings, picture: false),
    const SizedBox(height: 16),
    FilledButton.icon(
      onPressed: _busy ? null : _sendText,
      icon: const Icon(AppIcons.send),
      label: Text(l10n.shareTextOnly, textAlign: TextAlign.center),
    ),
    const SizedBox(height: AppSpacing.unit),
    OutlinedButton.icon(
      onPressed: _busy ? null : _copyText,
      icon: const Icon(AppIcons.copy),
      label: Text(l10n.shareCopy, textAlign: TextAlign.center),
    ),
    ?said,
  ];

  List<Widget> _pictures(
    AppLocalizations l10n,
    AppSettings settings,
    Widget? said,
  ) {
    final theme = Theme.of(context);
    final look = _look(settings);
    final plan = _plan(look);
    final frames = plan.frames;
    final page = min(_page, frames.length - 1);
    final format = plan.storyFits ? settings.share.format : ShareFormat.post;
    final many = frames.length > 1;
    final series = many && !widget.wird;
    final dhikr = frames[page].data.dhikr;
    final screen = MediaQuery.sizeOf(context).height;
    final previewHeight = max(
      180.0,
      (screen * 0.4).clamp(200.0, 440.0) - (many ? 76 : 0),
    );

    String lookName(ShareLook look) => switch (look) {
      ShareLook.midnight => l10n.shareLookMidnight,
      ShareLook.ivory => l10n.shareLookIvory,
      ShareLook.emerald => l10n.shareLookEmerald,
      ShareLook.plain => l10n.shareLookPlain,
      ShareLook.maroon => l10n.shareLookMaroon,
      ShareLook.dusk => l10n.shareLookDusk,
      ShareLook.sand => l10n.shareLookSand,
    };

    String pageName(int i) =>
        l10n.sharePage(settings.number(i + 1), settings.number(frames.length));

    final drawing = _drawing;
    final busyLabel = drawing != null && drawing.of > 1
        ? l10n.sharePreparingPage(
            settings.number(drawing.number),
            settings.number(drawing.of),
          )
        : l10n.sharePreparing;

    Widget chip(String label, ShareFormat value, {bool enabled = true}) =>
        ChoiceChip(
          label: Text(label),
          selected: format == value,
          materialTapTargetSize: MaterialTapTargetSize.padded,
          onSelected: !enabled || _busy
              ? null
              : (_) => _remember((p) => p.copyWith(format: value)),
        );

    Widget quiet(String text) => Text(
      text,
      textAlign: TextAlign.center,
      style: theme.textTheme.bodySmall,
    );

    final at = ShareLook.values.indexOf(look);
    return [
      Semantics(
        container: true,
        image: true,
        label: l10n.sharePreview,
        value: [?dhikr.textBefore, dhikr.text].join('\n'),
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
            height: previewHeight,
            child: LayoutBuilder(
              builder: (context, box) {
                // As wide as the picture, so that the neighbours peek in.
                final aspect = format == ShareFormat.story
                    ? shareWidth / storyHeight
                    : 0.9;
                final fraction = ((previewHeight * aspect + 20) / box.maxWidth)
                    .clamp(0.3, 0.84);
                final controller = _controller(fraction, at);
                return PageView.builder(
                  key: ValueKey(fraction),
                  controller: controller,
                  itemCount: ShareLook.values.length,
                  onPageChanged: (i) => _remember(
                    (p) => p.copyWith(look: ShareLook.values[i].name),
                  ),
                  itemBuilder: (context, i) {
                    final option = ShareLook.values[i];
                    final shown = _plan(option).frames;
                    return GestureDetector(
                      onTap: () => _turnTo(i),
                      child: AnimatedOpacity(
                        opacity: option == look ? 1 : 0.55,
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : AppMotion.standard,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: _Thumbnail(
                            shown[min(page, shown.length - 1)],
                            option,
                            border: context.colors.border,
                            cardKey: option == look
                                ? const ValueKey('sharePreviewCard')
                                : null,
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
      if (many) ...[
        const SizedBox(height: AppSpacing.unit),
        SizedBox(
          height: 68,
          child: Center(
            child: ListView.separated(
              shrinkWrap: true,
              scrollDirection: Axis.horizontal,
              itemCount: frames.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(width: AppSpacing.unit),
              itemBuilder: (context, i) => Semantics(
                button: true,
                selected: i == page,
                label: pageName(i),
                excludeSemantics: true,
                onTap: () => setState(() => _page = i),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _page = i),
                  child: SizedBox(
                    width: AppSpacing.minTouchTarget,
                    child: _Thumbnail(
                      frames[i],
                      look,
                      border: i == page
                          ? context.colors.gold
                          : context.colors.border,
                      thick: i == page,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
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
                    lookName(look),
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
      Semantics(
        container: true,
        explicitChildNodes: true,
        label: l10n.shareFormat,
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.unit,
          children: [
            chip(l10n.shareStory, ShareFormat.story, enabled: plan.storyFits),
            chip(l10n.sharePost, ShareFormat.post),
            Semantics(
              expanded: _options,
              child: TextButton.icon(
                onPressed: () => setState(() => _options = !_options),
                icon: Icon(_options ? AppIcons.collapse : AppIcons.expand),
                label: Text(l10n.shareOptions),
              ),
            ),
          ],
        ),
      ),
      if (!plan.storyFits) quiet(l10n.shareStoryTooLong),
      if (series) quiet(l10n.shareSeries(settings.number(frames.length))),
      if (_options) ..._choices(l10n, settings),
      const SizedBox(height: 12),
      FilledButton.icon(
        onPressed: _busy ? null : () => _sendPictures(package: whatsAppPackage),
        icon: Icon(_busy ? AppIcons.busy : AppIcons.send),
        label: Text(
          _busy ? busyLabel : l10n.shareWhatsApp,
          textAlign: TextAlign.center,
        ),
      ),
      const SizedBox(height: 4),
      quiet(l10n.shareWhatsAppHint),
      ?said,
      const SizedBox(height: 12),
      _Targets([
        for (final target in ShareTarget.values)
          if (target.packages.where(_installed.contains).firstOrNull
              case final package?)
            (
              icon: target.icon,
              label: target.label,
              onTap: () => _sendPictures(package: package),
            ),
        (icon: AppIcons.savePicture, label: l10n.shareSave, onTap: _save),
        (icon: AppIcons.copy, label: l10n.shareCopy, onTap: _copyText),
        (
          icon: AppIcons.moreApps,
          label: l10n.shareOtherApps,
          onTap: _sendPictures,
        ),
        (icon: AppIcons.text, label: l10n.shareTextOnly, onTap: _sendText),
      ], enabled: !_busy),
    ];
  }

  /// What the picture and the text show, as chips that stay under the preview,
  /// so that every choice is seen at once. Only what these adhkar have.
  List<Widget> _choices(
    AppLocalizations l10n,
    AppSettings settings, {
    bool picture = true,
  }) {
    final theme = Theme.of(context).textTheme;
    final prefs = settings.share;
    final dhikrs = widget.items.map((i) => i.dhikr);
    final english = settings.language == AppLanguage.english;
    Widget option(String label, bool value, SharePrefs Function(bool) edit) =>
        FilterChip(
          label: Text(label),
          selected: value,
          materialTapTargetSize: MaterialTapTargetSize.padded,
          onSelected: _busy ? null : (on) => _remember((_) => edit(on)),
        );
    return [
      const SizedBox(height: 4),
      Text(
        l10n.shareChoose,
        textAlign: TextAlign.center,
        style: theme.titleSmall,
      ),
      Semantics(
        container: true,
        explicitChildNodes: true,
        label: l10n.shareChoose,
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.unit,
          children: [
            if (dhikrs.any(
              (d) =>
                  (english ? d.english?.virtue : null) != null ||
                  d.shownVirtue != null,
            ))
              option(
                l10n.shareShowVirtue,
                _cards.any((c) => c.virtue != null),
                (on) => prefs.copyWith(virtue: on),
              ),
            if (dhikrs.any(
              (d) => attributionOf(
                d,
                source: (english ? d.english?.source : null) ?? d.source,
                grade: false,
              ).isNotEmpty,
            ))
              option(
                l10n.shareShowSource,
                prefs.source,
                (on) => prefs.copyWith(source: on),
              ),
            if (dhikrs.any((d) => d.grade != null))
              option(
                l10n.shareShowGrade,
                prefs.grade,
                (on) => prefs.copyWith(grade: on),
              ),
            if (dhikrs.any((d) => d.quranRefs.isNotEmpty))
              option(
                l10n.shareShowVerses,
                prefs.verses,
                (on) => prefs.copyWith(verses: on),
              ),
            if (widget.wird || dhikrs.any((d) => d.isCounted && d.repeat > 1))
              option(
                l10n.shareShowTimes,
                prefs.times,
                (on) => prefs.copyWith(times: on),
              ),
            if (dhikrs.any((d) => d.occasion != null))
              option(
                l10n.shareShowOccasion,
                prefs.occasion,
                (on) => prefs.copyWith(occasion: on),
              ),
            if (english && dhikrs.any((d) => d.english != null))
              option(
                l10n.shareShowTranslation,
                prefs.translation,
                (on) => prefs.copyWith(translation: on),
              ),
            option(
              l10n.shareShowApp,
              prefs.appName,
              (on) => prefs.copyWith(appName: on),
            ),
          ],
        ),
      ),
      if (dhikrs.any((d) => creditsOf(d).isNotEmpty))
        Text(
          l10n.shareSiteStays,
          textAlign: TextAlign.center,
          style: theme.bodySmall,
        ),
      if (picture)
        SwitchListTile(
          value: prefs.withText,
          onChanged: _busy
              ? null
              : (on) => _remember((_) => prefs.copyWith(withText: on)),
          title: Text(l10n.shareSendText, style: theme.bodyMedium),
          contentPadding: EdgeInsets.zero,
        ),
    ];
  }
}

/// A picture made small, with a line around it so that a pale one does not
/// melt into the sheet.
class _Thumbnail extends StatelessWidget {
  const _Thumbnail(
    this.frame,
    this.look, {
    required this.border,
    this.thick = false,
    this.cardKey,
  });

  final ShareFrame frame;
  final ShareLook look;
  final Color border;
  final bool thick;
  final Key? cardKey;

  @override
  Widget build(BuildContext context) => Center(
    child: FittedBox(
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border.all(color: border, width: thick ? 40 : 4),
        ),
        child: RepaintBoundary(
          child: MediaQuery(
            data: const MediaQueryData(),
            child: ShareCard.of(frame, look: look, key: cardKey),
          ),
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

typedef _Target = ({IconData icon, String label, VoidCallback onTap});

/// The compact ways to send, in columns of equal width.
class _Targets extends StatelessWidget {
  const _Targets(this.targets, {required this.enabled});

  final List<_Target> targets;
  final bool enabled;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      // A name must not break inside a word: large text takes wider columns.
      final columns = box.maxWidth < 340
          ? (scale > 1.3 ? 1 : 3)
          : (scale > 1.3 ? 2 : 4);
      final width = (box.maxWidth - (columns - 1) * AppSpacing.unit) / columns;
      final colors = context.colors;
      final theme = Theme.of(context).textTheme;
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: AppSpacing.unit,
        runSpacing: AppSpacing.unit,
        children: [
          for (final target in targets)
            SizedBox(
              width: width.floorToDouble(),
              child: OutlinedButton(
                onPressed: enabled ? target.onTap : null,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(AppSpacing.minTouchTarget, 60),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 8,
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
                      target.icon,
                      size: AppIconSize.normal,
                      color: colors.gold,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      target.label,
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
