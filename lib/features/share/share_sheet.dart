import 'dart:math';
import 'dart:ui' as ui;

import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_actions.dart';
import 'package:adhkari/features/dhikr/share_text.dart';
import 'package:adhkari/features/share/share_card.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

const String whatsAppPackage = 'com.whatsapp';

/// The look and size chosen last time. Kept only while the app is running.
class ShareChoice extends Notifier<({ShareLook look, ShareFormat format})> {
  @override
  ({ShareLook look, ShareFormat format}) build() =>
      (look: ShareLook.midnight, format: ShareFormat.story);

  void look(ShareLook look) => state = (look: look, format: state.format);
  void format(ShareFormat format) => state = (look: state.look, format: format);
}

final shareChoiceProvider =
    NotifierProvider<ShareChoice, ({ShareLook look, ShareFormat format})>(
      ShareChoice.new,
    );

/// The words of the picture of [dhikr]. The picture is Arabic in both
/// languages; who recorded it and the occasion follow the language of the app,
/// like the shared text.
ShareCardData shareCardData(Dhikr dhikr, AppSettings settings) {
  final arabic = lookupAppLocalizations(const Locale('ar'));
  final english = settings.language == AppLanguage.english
      ? dhikr.english
      : null;
  return ShareCardData(
    dhikr: dhikr,
    appName: arabic.appTitle,
    attribution: attributionOf(dhikr, source: english?.source ?? dhikr.source),
    occasion: english?.occasion ?? dhikr.occasion,
    references: [
      for (final r in dhikr.quranRefs)
        r.from == r.to
            ? arabic.verseRef(r.surahName, formatNumber(r.from, eastern: true))
            : arabic.verseRangeRef(
                r.surahName,
                formatNumber(r.from, eastern: true),
                formatNumber(r.to, eastern: true),
              ),
    ],
    repeatLabel: dhikr.repeat > 1
        ? arabic.times(dhikr.repeat, formatNumber(dhikr.repeat, eastern: true))
        : null,
    unreviewedLabel: dhikr.reviewed ? null : arabic.unreviewed,
    site: citesHadeethEnc(dhikr) ? hadeethEncCredit : null,
  );
}

Future<void> showShareSheet(BuildContext context, Dhikr dhikr) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => ShareSheet(dhikr),
    );

enum _Problem { noWhatsApp, image, text }

class ShareSheet extends ConsumerStatefulWidget {
  const ShareSheet(this.dhikr, {super.key});

  final Dhikr dhikr;

  @override
  ConsumerState<ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends ConsumerState<ShareSheet> {
  final _picture = GlobalKey();

  /// Set while something is being sent, so that a second tap sends nothing.
  bool _busy = false;
  _Problem? _problem;

  Future<void> _run(Future<_Problem?> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    _Problem? problem;
    try {
      problem = await action();
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = problem;
        });
      }
    }
  }

  /// The preview, at the full size of the picture.
  Future<Uint8List> _png() async {
    await WidgetsBinding.instance.endOfFrame;
    final boundary =
        _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  Future<void> _sendPicture({String? package}) => _run(() async {
    final platform = ref.read(platformProvider);
    try {
      final png = await _png();
      var result = await platform.shareImage(png, package: package);
      final missing = result == ImageShare.notInstalled;
      if (missing) result = await platform.shareImage(png);
      if (result != ImageShare.opened) return _Problem.image;
      return missing ? _Problem.noWhatsApp : null;
    } catch (e, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: e, stack: stack, library: 'share'),
      );
      return _Problem.image;
    }
  });

  Future<void> _sendText() => _run(() async {
    final text = shareTextFor(
      widget.dhikr,
      AppLocalizations.of(context),
      ref.read(settingsProvider),
    );
    try {
      final opened = await ref.read(platformProvider).shareText(text);
      return opened ? null : _Problem.text;
    } on PlatformException {
      return _Problem.text;
    } on MissingPluginException {
      return _Problem.text;
    }
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final data = shareCardData(widget.dhikr, ref.watch(settingsProvider));
    final choice = ref.watch(shareChoiceProvider);
    final look = choice.look;
    final storyFits = storyFontSize(data) != null;
    final format = storyFits ? choice.format : ShareFormat.post;
    final set = ref.read(shareChoiceProvider.notifier);
    final height = MediaQuery.sizeOf(context).height;
    final dhikr = widget.dhikr;

    String lookName(ShareLook look) => switch (look) {
      ShareLook.midnight => l10n.shareLookMidnight,
      ShareLook.ivory => l10n.shareLookIvory,
      ShareLook.emerald => l10n.shareLookEmerald,
    };

    Widget choices(String label, List<Widget> chips) => Semantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: AppSpacing.unit,
        children: chips,
      ),
    );

    Widget chip({
      required String label,
      required bool selected,
      required VoidCallback? onSelected,
      Widget? avatar,
    }) => ChoiceChip(
      label: Text(label),
      avatar: avatar,
      selected: selected,
      showCheckmark: avatar == null,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      onSelected: onSelected == null ? null : (_) => onSelected(),
    );

    final problem = switch (_problem) {
      _Problem.noWhatsApp => l10n.shareNoWhatsApp,
      _Problem.image => l10n.shareImageFailed,
      _Problem.text => l10n.shareFailed,
      null => null,
    };

    return SingleChildScrollView(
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
              l10n.shareTitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 16),
          Semantics(
            container: true,
            image: true,
            label: l10n.sharePreview,
            value: [?dhikr.textBefore, dhikr.text].join('\n'),
            child: ExcludeSemantics(
              child: SizedBox(
                height: min(420, max(220, height * 0.46)),
                child: FittedBox(
                  // Outside the boundary, so the picture keeps its own size.
                  child: RepaintBoundary(
                    key: _picture,
                    child: MediaQuery(
                      data: const MediaQueryData(),
                      child: ShareCard(data, look: look, format: format),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          choices(l10n.shareFormat, [
            chip(
              label: l10n.shareStory,
              selected: format == ShareFormat.story,
              onSelected: storyFits
                  ? () => set.format(ShareFormat.story)
                  : null,
            ),
            chip(
              label: l10n.sharePost,
              selected: format == ShareFormat.post,
              onSelected: () => set.format(ShareFormat.post),
            ),
          ]),
          if (!storyFits)
            Text(
              l10n.shareStoryTooLong,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          const SizedBox(height: AppSpacing.unit),
          choices(l10n.shareLook, [
            for (final option in ShareLook.values)
              chip(
                label: lookName(option),
                selected: look == option,
                onSelected: () => set.look(option),
                avatar: _Swatch(option, selected: look == option),
              ),
          ]),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy
                ? null
                : () => _sendPicture(package: whatsAppPackage),
            icon: Icon(_busy ? Icons.hourglass_empty : Icons.send_outlined),
            label: Text(
              _busy ? l10n.sharePreparing : l10n.shareWhatsApp,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSpacing.unit),
          Text(
            l10n.shareWhatsAppHint,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
          if (problem != null)
            Semantics(
              liveRegion: true,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit),
                child: Text(
                  problem,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : _sendPicture,
            icon: const Icon(Icons.image_outlined),
            label: Text(l10n.shareOtherApps, textAlign: TextAlign.center),
          ),
          TextButton.icon(
            onPressed: _busy ? null : _sendText,
            icon: const Icon(Icons.notes_outlined),
            label: Text(l10n.shareTextOnly, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}

/// The colors of a look. The chosen one also has a check mark.
class _Swatch extends StatelessWidget {
  const _Swatch(this.look, {required this.selected});

  final ShareLook look;
  final bool selected;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: look.colors.background,
      border: Border.all(color: look.colors.goldBright, width: 2),
    ),
    child: SizedBox.square(
      dimension: 24,
      child: selected
          ? Icon(Icons.check, size: 16, color: look.colors.gold)
          : null,
    ),
  );
}
