import 'dart:async';

import 'package:adhkari/app/widgets/app_sheet.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_follow.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/quran_reading.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_text.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/features/quran/quran_pages.dart';
import 'package:adhkari/features/quran/quran_scroll.dart';
import 'package:adhkari/features/quran/quran_time.dart';
import 'package:adhkari/features/quran/verse_actions.dart';
import 'package:adhkari/features/quran/verse_paragraph.dart';
import 'package:adhkari/features/settings/choice_bar.dart';
import 'package:adhkari/features/settings/theme_choice.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// How long a verse that was only looked up must stay before it becomes the
/// place to continue from.
const _staying = Duration(seconds: 15);

/// Set once the reader has said how a verse is reached.
const quranHintKey = 'quranVerseHint';

/// Reads the Quran from a verse on, as pages of the mushaf or in one scroll.
/// The screen stays on, the place is kept and what is read is counted.
class QuranReaderScreen extends ConsumerStatefulWidget {
  const QuranReaderScreen({
    required this.surah,
    this.ayah = 1,
    this.visit = false,
    super.key,
  });

  final int surah;
  final int ayah;

  /// The verse was only looked up, as from the search or a bookmark: it does
  /// not replace the place to continue from until it is really read there.
  final bool visit;

  @override
  ConsumerState<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

class _QuranReaderScreenState extends ConsumerState<QuranReaderScreen> {
  var _scroll = GlobalKey<QuranScrollState>();
  var _pages = GlobalKey<QuranPagesState>();

  /// Where the view was opened, and the verse being read now.
  late VerseRef _anchor = VerseRef(widget.surah, widget.ayah);
  late final _current = ValueNotifier<VerseRef>(_anchor);

  /// Whether the last verse of a reading of some minutes is on the screen.
  final _done = ValueNotifier(false);

  /// Whether to say how a verse is reached: only the first time.
  bool _hint = false;

  /// The verse of the open sheet, and one that was looked up.
  VerseRef? _selected;
  VerseRef? _found;

  /// Whether the verse on the screen is only being looked at.
  late bool _visiting = widget.visit;

  /// Where the reader was before it came from elsewhere.
  QuranPlace? _home;
  Timer? _stay;
  double _scrolled = 0;

  /// The bars of the page mode.
  bool _bars = true;
  EdgeInsets _insets = EdgeInsets.zero;

  VerseRef? _saved;
  QuranText? _quran;
  late AppSettings _settings;
  late QuranLayout _layout;
  (double, QuranLayout)? _built;
  bool _started = false;

  late final ReadingMeter _meter = ReadingMeter(
    (index) => lettersOf(_quran!.verse(_quran!.refAt(index))),
  );
  late final PlatformBridge _platform;
  late final AppDatabase _db;
  late final DateTime Function() _clock;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _platform = ref.read(platformProvider);
    _db = ref.read(databaseProvider);
    _clock = ref.read(clockProvider);
    _platform.keepScreenOn(true).ignore();
    _lifecycle = AppLifecycleListener(
      onInactive: () {
        _rest();
        _meter.pause(_clock());
        _stay?.cancel();
      },
      onResume: () {
        _meter.resume(_clock());
        if (_visiting) _wait();
      },
    );
    if (_visiting) unawaited(_remember());
    unawaited(_offerHint());
  }

  Future<void> _offerHint() async {
    if (await _db.readValue(quranHintKey) != null) return;
    await _db.writeValue(quranHintKey, '1');
    if (mounted) setState(() => _hint = true);
  }

  @override
  void dispose() {
    _record(_meter.leave(_clock()));
    _stay?.cancel();
    _lifecycle.dispose();
    _platform.keepScreenOn(false).ignore();
    _current.dispose();
    _done.dispose();
    super.dispose();
  }

  // The place to continue from.

  /// Keeps the place that is about to be covered, so that it can be offered.
  /// With none there is nothing to protect.
  Future<void> _remember() async {
    final place = QuranPlace.decode(await _db.readValue(QuranPlace.storageKey));
    if (!mounted) return;
    if (place == null) {
      _commit();
    } else if (place.ref != _current.value) {
      setState(() => _home = place);
      if (_visiting) _wait();
    } else {
      _commit();
    }
  }

  void _wait() {
    _stay?.cancel();
    _stay = Timer(_staying, () {
      // Not while a sheet covers the verse.
      if (ModalRoute.of(context)?.isCurrent ?? true) {
        _commit();
      } else {
        _wait();
      }
    });
  }

  /// What is on the screen is now being read.
  void _commit() {
    if (!_visiting) return;
    _visiting = false;
    _stay?.cancel();
    _save();
  }

  void _save() {
    final quran = _quran;
    final verse = _current.value;
    if (quran == null || _visiting || verse == _saved) return;
    _saved = verse;
    final surah = quran.surah(verse.surah);
    unawaited(
      saveQuranPlace(
        _db,
        QuranPlace(verse, surah.name, latinName: surah.latinName),
      ),
    );
  }

  void _at(VerseRef verse) {
    _current.value = verse;
    _save();
  }

  // What was read.

  void _record((int, int)? read) {
    if (read == null) return;
    _db
        .addQuranReading(_settings.dayKeyAt(_clock()), read.$1, read.$2)
        .ignore();
  }

  /// The screen now shows these verses. Listening is not reading.
  void _count((VerseRef, VerseRef) shown) {
    final end = ref.read(readingEndProvider);
    _done.value =
        end != null &&
        _quran!.indexOf(shown.$1) <= _quran!.indexOf(end) &&
        _quran!.indexOf(end) <= _quran!.indexOf(shown.$2);
    if (ref.read(followedVerseProvider) != null) {
      _meter.reset();
      return;
    }
    _record(
      _meter.show(
        _quran!.indexOf(shown.$1),
        _quran!.indexOf(shown.$2),
        _clock(),
      ),
    );
  }

  // Where the views stand.

  (VerseRef, VerseRef) _pageVerses(int page) {
    final runs = _quran!.runsOfPage(page);
    return (
      VerseRef(runs.first.surah, runs.first.from),
      VerseRef(runs.last.surah, runs.last.to),
    );
  }

  /// Reads where the scroll stands.
  void _rest() {
    if (_quran == null || _layout == QuranLayout.pages) return;
    final shown = _scroll.currentState?.visible();
    if (shown == null) return;
    _count(shown);
    _at(shown.$1);
  }

  void _onPage(int page, {required bool turned}) {
    final shown = _pageVerses(page);
    _count(shown);
    // The verse it was opened at stays, while its page is shown.
    final meta = _quran!.meta!;
    _current.value = meta.pageOf(_anchor) == page ? _anchor : shown.$1;
    if (turned) {
      if (_found != null) setState(() => _found = null);
      _commit();
    }
    _save();
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    if (notification is ScrollUpdateNotification && _visiting) {
      _scrolled += notification.scrollDelta?.abs() ?? 0;
      if (_scrolled >= notification.metrics.viewportDimension) _commit();
    }
    if (notification is ScrollEndNotification) {
      // The scrolling can end before its last step is laid out.
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (mounted) _rest();
        })
        ..scheduleFrame();
    }
    return false;
  }

  /// Opens the view at [verse].
  void _open(VerseRef verse) {
    _meter.reset();
    setState(() {
      _anchor = _current.value = verse;
      _selected = null;
      _scroll = GlobalKey<QuranScrollState>();
      _pages = GlobalKey<QuranPagesState>();
      _started = false;
    });
    _save();
  }

  bool _onScreen(VerseRef verse) {
    final quran = _quran;
    if (quran == null) return false;
    if (_layout == QuranLayout.pages) {
      return quran.meta!.pageOf(verse) == quran.meta!.pageOf(_current.value);
    }
    final shown = _scroll.currentState?.visible();
    if (shown == null) return false;
    final index = quran.indexOf(verse);
    return quran.indexOf(shown.$1) <= index && index <= quran.indexOf(shown.$2);
  }

  /// Brings [verse] into view, wherever it is.
  void _show(VerseRef verse) {
    if (_quran == null) return;
    if (_layout == QuranLayout.pages) {
      _anchor = verse;
      _pages.currentState?.show(verse);
      _at(verse);
    } else if (!(_scroll.currentState?.show(verse) ?? false)) {
      _open(verse);
    }
  }

  /// Moves to a verse to look at it, as from the tafsir of its neighbor.
  void _visit(VerseRef verse) {
    if (!_visiting) {
      final surah = _quran!.surah(_current.value.surah);
      _home ??= QuranPlace(
        _current.value,
        surah.name,
        latinName: surah.latinName,
      );
      _visiting = true;
      _scrolled = 0;
    }
    _meter.reset();
    _wait();
    setState(() => _found = verse);
    _show(verse);
  }

  void _back() {
    final home = _home!;
    setState(() {
      _home = null;
      _found = null;
    });
    _visiting = false;
    _stay?.cancel();
    _open(home.ref);
  }

  Future<void> _tap(VerseRef verse) async {
    setState(() {
      _selected = verse;
      _found = null;
      _hint = false;
    });
    await showAppSheet<void>(
      context: context,
      useRootNavigator: true,
      builder: (_) => VerseSheet(QuranVerse(_quran!, verse, goTo: _visit)),
    );
    if (mounted) setState(() => _selected = null);
  }

  Future<void> _goToPage() async {
    final meta = _quran!.meta!;
    final page = await showDialog<int>(
      context: context,
      builder: (_) => GoToPageDialog(meta.pageStarts.length),
    );
    if (page == null || !mounted) return;
    // A page that was asked for is where the reading goes on.
    _visiting = false;
    _stay?.cancel();
    _open(meta.pageStarts[page - 1]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = _settings = ref.watch(settingsProvider);
    final loaded = ref.watch(quranProvider);
    final quran = _quran = loaded.value;
    final canPop = GoRouter.of(context).canPop();
    // The pages need the metadata.
    _layout = quran?.meta == null && settings.quranLayout == QuranLayout.pages
        ? QuranLayout.flow
        : settings.quranLayout;
    final paged = _layout == QuranLayout.pages;
    final bars = !paged || _bars || MediaQuery.accessibleNavigationOf(context);
    // Read here: under the app bar the top of the screen counts as taken.
    _insets = MediaQuery.viewPaddingOf(context);
    ref.listen(followedVerseProvider, (previous, verse) {
      if (verse == null) return;
      _meter.reset();
      // Along with whoever reads it. One who went to read something else while
      // listening is not pulled back at every verse.
      if (previous == null || _onScreen(previous) || _onScreen(verse)) {
        _show(verse);
      }
    });

    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (popped, _) {
        _rest();
        if (!popped) context.go(AppRoutes.quran);
      },
      child: Scaffold(
        extendBodyBehindAppBar: paged,
        appBar: !bars
            ? null
            : AppBar(
                leading: canPop
                    ? null
                    : BackButton(onPressed: () => context.go(AppRoutes.quran)),
                title: quran == null
                    ? null
                    : ValueListenableBuilder(
                        valueListenable: _current,
                        builder: (context, verse, _) {
                          final surah = quran.surah(verse.surah);
                          return Text(
                            surahTitle(settings, surah.name, surah.latinName),
                          );
                        },
                      ),
                actions: [
                  if (quran?.meta != null)
                    IconButton(
                      tooltip: l10n.quranGoToPage,
                      icon: const Icon(AppIcons.quran),
                      onPressed: _goToPage,
                    ),
                  IconButton(
                    tooltip: l10n.quranReading,
                    icon: const Icon(AppIcons.largeText),
                    onPressed: () => showAppSheet<void>(
                      context: context,
                      useRootNavigator: true,
                      builder: (_) => const _ReadingOptions(),
                    ),
                  ),
                ],
              ),
        body: switch (loaded) {
          AsyncData(value: final quran) => _reading(quran, settings, bars),
          AsyncError() => Center(child: Text(l10n.quranLoadError)),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }

  Widget _reading(QuranText quran, AppSettings settings, bool bars) {
    final l10n = AppLocalizations.of(context);
    final size = settings.quranReadingFontSize;
    final paged = _layout == QuranLayout.pages;
    final built = (size, _layout);
    if (_built != null && _built != built) {
      // A new size or layout moves every line: start again from the verse
      // being read.
      _anchor = _current.value;
      _scroll = GlobalKey<QuranScrollState>();
      _pages = GlobalKey<QuranPagesState>();
      _meter.reset();
      _started = false;
    }
    _built = built;
    // The address may name a verse that the surah does not have.
    if (!quran.contains(_anchor)) {
      _anchor = _current.value = VerseRef(
        _anchor.surah,
        _anchor.ayah.clamp(1, quran.surah(_anchor.surah).length),
      );
    }
    // Opening the reader is already a place, and the first screen is timed.
    _save();
    if (!_started) {
      _started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (paged) {
          // A page that scrolls starts at the verse asked for. One that
          // opens at a surah is there already.
          if (_anchor.ayah > 1) _pages.currentState?.show(_anchor);
          final (first, last) = _pageVerses(quran.meta!.pageOf(_anchor));
          // What stands above an opened surah is not read yet.
          _count((_anchor.ayah == 1 ? _anchor : first, last));
        } else {
          final shown = _scroll.currentState?.visible();
          if (shown != null) _count(shown);
        }
      });
    }

    final followed = ref.watch(followedVerseProvider);
    final style = VerseStyle(
      quran: quran,
      fontSize: size,
      // Pages are set closer, so that more of them fit the screen.
      height: paged ? quranPageLineHeight : 2.2,
      scaler: dhikrScaler(context, size),
      justify: _layout != QuranLayout.verses,
      bookmarks: {
        for (final mark
            in ref.watch(quranBookmarksProvider).value ??
                const <QuranBookmark>[])
          VerseRef(mark.surah, mark.ayah): mark,
      },
      marked: {?_selected, ?_found, ?followed},
      onVerse: (verse) => unawaited(_tap(verse)),
      hold: paged,
    );
    String title(Surah surah) =>
        l10n.quranSurahName(surahTitle(settings, surah.name, surah.latinName));

    final view = NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: paged
          ? QuranPages(
              key: _pages,
              style: style,
              page: quran.meta!.pageOf(_anchor),
              title: title,
              number: settings.number,
              // Who asked for a larger text scrolls instead.
              shrink:
                  settings.quranFontSize <= AppSettings.defaultQuranFontSize &&
                  !settings.seniorMode &&
                  MediaQuery.textScalerOf(context).scale(14) <= 14 * 1.3,
              insets: _insets,
              top: _anchor.ayah == 1 ? _anchor : null,
              end: ref.watch(readingEndProvider),
              endLine: l10n.hifzDoneForNow,
              onPage: _onPage,
              onTap: () => setState(() => _bars = !_bars),
            )
          : QuranScroll(
              key: _scroll,
              style: style,
              anchor: _anchor,
              byVerse: _layout == QuranLayout.verses,
              title: title,
            ),
    );

    final foot = _Foot(
      home: _home,
      current: _current,
      done: _done,
      paged: paged,
      onBack: _back,
      hint: _hint,
      onHintSeen: () => setState(() => _hint = false),
    );
    if (paged) {
      return Stack(
        children: [
          Positioned.fill(child: view),
          if (bars)
            PositionedDirectional(start: 0, end: 0, bottom: 0, child: foot),
        ],
      );
    }
    final meta = quran.meta;
    return Column(
      children: [
        if (meta != null)
          ValueListenableBuilder(
            valueListenable: _current,
            builder: (context, verse, _) => Text(
              [
                l10n.quranPage(settings.number(meta.pageOf(verse))),
                l10n.quranJuzName(settings.number(meta.juzOf(verse))),
              ].join(' · '),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: context.colors.textSecondary),
            ),
          ),
        Expanded(child: view),
        foot,
      ],
    );
  }
}

/// Under the text: the way back to the place that was covered. Under a page it
/// lies over the page number, which it repeats, and says how to reach a verse.
class _Foot extends ConsumerWidget {
  const _Foot({
    required this.home,
    required this.current,
    required this.done,
    required this.paged,
    required this.onBack,
    required this.hint,
    required this.onHintSeen,
  });

  final bool hint;
  final VoidCallback onHintSeen;
  final QuranPlace? home;
  final ValueNotifier<VerseRef> current;
  final ValueNotifier<bool> done;
  final bool paged;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListenableBuilder(
    listenable: Listenable.merge([current, done]),
    builder: (context, _) {
      final verse = current.value;
      final l10n = AppLocalizations.of(context);
      final settings = ref.watch(settingsProvider);
      final style = Theme.of(context).textTheme.bodySmall;
      final meta = ref.watch(quranProvider).value?.meta;
      final place = home?.ref == verse ? null : home;
      if (place == null && !paged && !done.value && !hint) {
        return const SizedBox.shrink();
      }

      final action = place == null
          ? Text(
              done.value
                  ? l10n.hifzDoneForNow
                  : hint
                  ? (paged ? l10n.quranFirstHold : l10n.quranFirstTap)
                  : l10n.quranHoldHint,
              textAlign: TextAlign.center,
              style: hint && !done.value
                  ? style?.copyWith(color: context.colors.gold)
                  : style,
            )
          : TextButton(
              onPressed: onBack,
              child: Text(
                l10n.quranBackToPlace(
                  l10n.placeOf(
                    settings,
                    place.surahName,
                    place.latinName,
                    place.ref.ayah,
                  ),
                ),
                textAlign: TextAlign.center,
              ),
            );
      return Material(
        color: context.colors.background,
        child: SafeArea(
          top: false,
          // As high as the foot of a page, whatever the size of the text.
          child: SizedBox(
            height: quranFootHeight,
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.screenMargin,
              ),
              child: Row(
                children: [
                  if (paged && meta != null) ...[
                    Text(
                      settings.number(meta.pageOf(verse)),
                      textScaler: TextScaler.noScaling,
                      style: style,
                    ),
                    const SizedBox(width: AppSpacing.unit),
                  ],
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) => FittedBox(
                        fit: BoxFit.scaleDown,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth,
                          ),
                          child: action,
                        ),
                      ),
                    ),
                  ),
                  if (hint && place == null && !done.value)
                    IconButton(
                      tooltip: l10n.close,
                      icon: const Icon(
                        AppIcons.close,
                        size: AppIconSize.inline,
                      ),
                      onPressed: onHintSeen,
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Asks for a page of the Madinah mushaf and gives it back.
class GoToPageDialog extends StatefulWidget {
  const GoToPageDialog(this.last, {super.key});

  final int last;

  @override
  State<GoToPageDialog> createState() => _GoToPageDialogState();
}

class _GoToPageDialogState extends State<GoToPageDialog> {
  final _field = TextEditingController();
  bool _wrong = false;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _go() {
    final page = parseNumber(_field.text);
    if (page == null || page < 1 || page > widget.last) {
      setState(() => _wrong = true);
    } else {
      Navigator.pop(context, page);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.quranGoToPage),
      content: Consumer(
        builder: (context, ref, _) {
          final number = ref.watch(settingsProvider).number;
          final range = l10n.quranPageHint(number(widget.last));
          return TextField(
            controller: _field,
            autofocus: true,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.go,
            onSubmitted: (_) => _go(),
            decoration: InputDecoration(
              hintText: range,
              errorText: _wrong ? range : null,
              errorMaxLines: 3,
            ),
          );
        },
      ),
      actions: [FilledButton(onPressed: _go, child: Text(l10n.quranGo))],
    );
  }
}

class _ReadingOptions extends ConsumerWidget {
  const _ReadingOptions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.screenMargin,
        0,
        AppSpacing.screenMargin,
        AppSpacing.unit * 3,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ChoiceBar<QuranLayout>(
            choices: [
              (
                value: QuranLayout.pages,
                label: l10n.quranLayoutPages,
                icon: AppIcons.quran,
              ),
              (
                value: QuranLayout.flow,
                label: l10n.quranLayoutFlow,
                icon: AppIcons.text,
              ),
              (
                value: QuranLayout.verses,
                label: l10n.quranLayoutVerses,
                icon: AppIcons.list,
              ),
            ],
            selected: settings.quranLayout,
            onSelected: (layout) => controller
                .change((s) => s.copyWith(quranLayout: layout))
                .ignore(),
          ),
          const SizedBox(height: AppSpacing.unit * 2),
          Text(l10n.quranTextSize, style: theme.titleMedium),
          Slider(
            value: settings.quranFontSize,
            min: AppSettings.minFontSize,
            max: AppSettings.maxFontSize,
            divisions: (AppSettings.maxFontSize - AppSettings.minFontSize) ~/ 2,
            label: settings.number(settings.quranFontSize.round()),
            semanticFormatterCallback: (value) =>
                '${l10n.quranTextSize} ${settings.number(value.round())}',
            onChanged: (value) => controller
                .change((s) => s.copyWith(quranFontSize: value))
                .ignore(),
          ),
          const SizedBox(height: AppSpacing.unit),
          const ThemeChoice(),
        ],
      ),
    );
  }
}
