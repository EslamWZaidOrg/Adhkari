import 'dart:async';
import 'dart:math';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/my_wird.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_actions.dart';
import 'package:adhkari/features/dhikr/share_text.dart';
import 'package:adhkari/features/share/link_option.dart';
import 'package:adhkari/features/share/picture_sender.dart';
import 'package:adhkari/features/share/share_card.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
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
/// in their wird. The public [link] of the app, while there is one, is drawn as
/// a QR code unless the user hid it.
ShareCardData shareCardData(
  Dhikr dhikr,
  AppSettings settings, {
  int? times,
  String? link,
}) {
  final arabic = lookupAppLocalizations(const Locale('ar'));
  final prefs = settings.share;
  final english = settings.language == AppLanguage.english
      ? dhikr.english
      : null;
  String counted(int n) => arabic.times(n, formatNumber(n, eastern: true));
  final virtue = english?.virtue ?? dhikr.shownVirtue;
  final data = ShareCardData(
    dhikr: dhikr,
    appName: arabic.shareAppName,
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
    virtueLabel: virtue == null || isArabic(virtue)
        ? arabic.virtueLabel
        : lookupAppLocalizations(const Locale('en')).virtueLabel,
    translation: prefs.translation ? english?.text : null,
    link: prefs.qr ? link : null,
    scanHint: arabic.inviteScan,
  );
  if (virtue == null || prefs.virtue == false) return data;
  final withVirtue = data.withVirtue(virtue);
  final comfortable = (storyFontSize(withVirtue) ?? 0) >= _virtueComfortSize;
  return prefs.virtue == true || comfortable ? withVirtue : data;
}

Future<void> showShareSheet(BuildContext context, Dhikr dhikr) =>
    showShareModal(context, ShareSheet(dhikr));

/// Shares the whole wird of the user, as text or as one picture for each dhikr.
Future<void> showWirdShareSheet(BuildContext context, List<MyWirdEntry> wird) =>
    showShareModal(context, WirdShareSheet(wird));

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

/// The pictures of one size: null when a Status cannot hold them.
typedef _Plan = ({bool storyFits, List<ShareFrame> frames});

class _Sheet extends ConsumerStatefulWidget {
  const _Sheet(this.items, {this.wird = false});

  final List<_Item> items;
  final bool wird;

  @override
  ConsumerState<_Sheet> createState() => _SheetState();
}

class _SheetState extends ConsumerState<_Sheet> with PictureSender {
  /// The page of a series that the preview shows.
  int _page = 0;
  bool _options = false;

  /// Planning measures every text many times, so it is done once for each
  /// kind of look, until a choice that changes the pictures is made.
  Object? _plannedFor;
  List<ShareCardData> _cards = const [];
  final _plans = <bool, _Plan>{};

  /// Too many pictures for one message: only the text is offered.
  bool get _tooMany => widget.wird && widget.items.length > maxSharePages;

  void _prepare(AppSettings settings, String? link) {
    final share = settings.share;
    final key = (
      link,
      share.qr,
      settings.language,
      share.format,
      share.virtue,
      share.times,
      share.occasion,
      share.source,
      share.grade,
      share.verses,
      share.translation,
    );
    if (key == _plannedFor) return;
    _plannedFor = key;
    _cards = [
      for (final item in widget.items)
        shareCardData(item.dhikr, settings, times: item.times, link: link),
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

  void _remember(SharePrefs Function(SharePrefs) edit) {
    setState(clearMessage);
    unawaited(
      ref
          .read(settingsProvider.notifier)
          .change((s) => s.copyWith(share: edit(s.share))),
    );
  }

  /// A whole wird is not one thing that could be offered to others.
  @override
  String? get sharedId =>
      widget.items.length == 1 ? widget.items.single.dhikr.id : null;

  /// One dhikr can also travel as a link, while the app has a page for it.
  bool get _hasLink => !widget.wird && ref.read(wirdPageProvider) != null;

  @override
  Widget? get underMainButton => !_hasLink
      ? null
      : LinkOption(
          widget.items.single.dhikr,
          enabled: !busy,
          onSent: () {
            if (mounted) noteShared('text');
          },
        );

  @override
  List<Widget> picturesToSend() {
    final look = chosenLook(ref.read(settingsProvider));
    return [
      for (final frame in _plan(look).frames) ShareCard.of(frame, look: look),
    ];
  }

  @override
  bool get sendsTextWithPictures => ref.read(settingsProvider).share.withText;

  /// The text has what the picture shows, in the language of the app.
  @override
  String textToSend() {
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
      appName: l10n.shareAppName,
      link: ref.read(appLinkProvider),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    _prepare(settings, ref.watch(appLinkProvider));
    ref.watch(wirdPageProvider);
    final title = widget.wird
        ? l10n.shareWirdTitle
        : widget.items.single.dhikr.isCounted
        ? l10n.shareTitle
        : l10n.shareHadithTitle;
    return ShareSheetBody(
      title: title,
      offScreen: offScreen,
      children: _tooMany
          ? _textOnly(l10n, settings)
          : _pictures(l10n, settings),
    );
  }

  /// For a wird with more adhkar than pictures can be sent.
  List<Widget> _textOnly(AppLocalizations l10n, AppSettings settings) => [
    Text(
      l10n.shareWirdTooMany(settings.number(maxSharePages)),
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodyLarge,
    ),
    ..._choices(l10n, settings, picture: false),
    const SizedBox(height: 16),
    FilledButton.icon(
      onPressed: busy ? null : sendText,
      icon: const Icon(AppIcons.send),
      label: Text(l10n.shareTextOnly, textAlign: TextAlign.center),
    ),
    const SizedBox(height: AppSpacing.unit),
    OutlinedButton.icon(
      onPressed: busy ? null : copyText,
      icon: const Icon(AppIcons.copy),
      label: Text(l10n.shareCopy, textAlign: TextAlign.center),
    ),
    ?said,
  ];

  List<Widget> _pictures(AppLocalizations l10n, AppSettings settings) {
    final theme = Theme.of(context);
    final look = chosenLook(settings);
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
      (screen * 0.4).clamp(200.0, 440.0) -
          (many ? 76 : 0) -
          // The link under the button takes room from the picture.
          (_hasLink ? 72 : 0),
    );

    String pageName(int i) =>
        l10n.sharePage(settings.number(i + 1), settings.number(frames.length));

    Widget quiet(String text) => Text(
      text,
      textAlign: TextAlign.center,
      style: theme.textTheme.bodySmall,
    );

    return [
      LookCarousel(
        look: look,
        onSelected: (look) => _remember((p) => p.copyWith(look: look.name)),
        height: previewHeight,
        aspect: format == ShareFormat.story ? shareWidth / storyHeight : 0.9,
        semanticsValue: [?dhikr.textBefore, dhikr.text].join('\n'),
        picture: (option) {
          final shown = _plan(option).frames;
          return ShareCard.of(
            shown[min(page, shown.length - 1)],
            look: option,
            key: option == look ? const ValueKey('sharePreviewCard') : null,
          );
        },
        between: !many
            ? null
            : Padding(
                padding: const EdgeInsets.only(top: AppSpacing.unit),
                child: SizedBox(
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
                            child: ShareThumbnail(
                              ShareCard.of(frames[i], look: look),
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
              ),
      ),
      ShareFormatChips(
        format: format,
        storyFits: plan.storyFits,
        onSelected: busy
            ? null
            : (value) => _remember((p) => p.copyWith(format: value)),
        trailing: Semantics(
          expanded: _options,
          child: TextButton.icon(
            onPressed: () => setState(() => _options = !_options),
            icon: Icon(_options ? AppIcons.collapse : AppIcons.expand),
            label: Text(l10n.shareOptions),
          ),
        ),
      ),
      if (!plan.storyFits) quiet(l10n.shareStoryTooLong),
      if (series) quiet(l10n.shareSeries(settings.number(frames.length))),
      if (_options) ..._choices(l10n, settings),
      const SizedBox(height: 12),
      ...sendChoices,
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
          onSelected: busy ? null : (on) => _remember((_) => edit(on)),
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
            if (picture && ref.watch(appLinkProvider) != null)
              option(
                l10n.shareShowQr,
                prefs.qr,
                (on) => prefs.copyWith(qr: on),
              ),
          ],
        ),
      ),
      if (picture)
        SwitchListTile(
          value: prefs.withText,
          onChanged: busy
              ? null
              : (on) => _remember((_) => prefs.copyWith(withText: on)),
          title: Text(l10n.shareSendText, style: theme.bodyMedium),
          contentPadding: EdgeInsets.zero,
        ),
    ];
  }
}
