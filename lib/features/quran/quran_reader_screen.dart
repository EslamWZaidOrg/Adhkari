import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_follow.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/features/quran/surah_view.dart';
import 'package:adhkari/features/quran/verse_actions.dart';
import 'package:adhkari/features/settings/theme_choice.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Reads the Quran from a verse on. The screen stays on, and the place is kept
/// whenever the scrolling rests and when the reader is left.
class QuranReaderScreen extends ConsumerStatefulWidget {
  const QuranReaderScreen({required this.surah, this.ayah = 1, super.key});

  final int surah;
  final int ayah;

  @override
  ConsumerState<QuranReaderScreen> createState() => _QuranReaderScreenState();
}

class _QuranReaderScreenState extends ConsumerState<QuranReaderScreen> {
  var _view = GlobalKey<SurahViewState>();

  late int _surah = widget.surah;

  /// Where the view was opened, and the verse at its top now.
  late int _anchor = widget.ayah;
  late final _current = ValueNotifier<int>(widget.ayah);

  int? _selected;
  VerseRef? _saved;

  /// The text size and layout the view was built with.
  (double, bool)? _layout;

  late final PlatformBridge _platform;
  late final AppDatabase _db;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _platform = ref.read(platformProvider);
    _db = ref.read(databaseProvider);
    _platform.keepScreenOn(true).ignore();
    _lifecycle = AppLifecycleListener(onInactive: _rest);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _platform.keepScreenOn(false).ignore();
    _current.dispose();
    super.dispose();
  }

  void _keep(QuranText quran, int ayah) {
    final surah = quran.surah(_surah);
    final place = surah.ref(ayah.clamp(1, surah.length));
    if (place == _saved) return;
    _saved = place;
    unawaited(
      saveQuranPlace(
        _db,
        QuranPlace(place, surah.name, latinName: surah.latinName),
      ),
    );
  }

  /// Reads where the view stands and keeps it.
  void _rest() {
    final quran = ref.read(quranProvider).value;
    final top = _view.currentState?.topVerse();
    if (quran == null || top == null) return;
    _current.value = top;
    _keep(quran, top);
  }

  void _open(int surah, [int ayah = 1]) => setState(() {
    _surah = surah;
    _anchor = _current.value = ayah;
    _selected = null;
    _view = GlobalKey<SurahViewState>();
  });

  /// Keeps the followed verse in view, in another surah too.
  void _follow(VerseRef? verse) {
    if (verse == null || ref.read(quranProvider).value == null) return;
    if (verse.surah != _surah ||
        !(_view.currentState?.show(verse.ayah) ?? false)) {
      _open(verse.surah, verse.ayah);
    }
  }

  Future<void> _tap(QuranText quran, int ayah) async {
    setState(() => _selected = ayah);
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) =>
          VerseSheet(QuranVerse(quran, quran.surah(_surah).ref(ayah))),
    );
    if (mounted) setState(() => _selected = null);
  }

  Future<void> _goToPage(QuranText quran) async {
    final page = await showDialog<int>(
      context: context,
      builder: (_) => GoToPageDialog(quran.meta!.pageStarts.length),
    );
    if (page == null || !mounted) return;
    final start = quran.meta!.pageStarts[page - 1];
    _open(start.surah, start.ayah);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final loaded = ref.watch(quranProvider);
    final quran = loaded.value;
    final canPop = GoRouter.of(context).canPop();
    ref.listen(followedVerseProvider, (_, verse) => _follow(verse));

    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (popped, _) {
        _rest();
        if (!popped) context.go(AppRoutes.quran);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: canPop
              ? null
              : BackButton(onPressed: () => context.go(AppRoutes.quran)),
          title: quran == null
              ? null
              : Text(
                  surahTitle(
                    settings,
                    quran.surah(_surah).name,
                    quran.surah(_surah).latinName,
                  ),
                ),
          actions: [
            if (quran?.meta != null)
              IconButton(
                tooltip: l10n.quranGoToPage,
                icon: const Icon(AppIcons.quran),
                onPressed: () => _goToPage(quran!),
              ),
            IconButton(
              tooltip: l10n.quranReading,
              icon: const Icon(AppIcons.largeText),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                useRootNavigator: true,
                isScrollControlled: true,
                useSafeArea: true,
                showDragHandle: true,
                builder: (_) => const _ReadingOptions(),
              ),
            ),
          ],
        ),
        body: switch (loaded) {
          AsyncData(value: final quran) => _reading(quran, settings),
          AsyncError() => Center(child: Text(l10n.quranLoadError)),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }

  Widget _reading(QuranText quran, AppSettings settings) {
    final l10n = AppLocalizations.of(context);
    final surah = quran.surah(_surah);
    final layout = (settings.quranReadingFontSize, settings.quranByVerse);
    if (_layout != null && _layout != layout) {
      // A new size moves every line: start again from the verse being read.
      _anchor = _current.value;
      _view = GlobalKey<SurahViewState>();
    }
    _layout = layout;
    final marks = {
      for (final mark
          in ref.watch(quranBookmarksProvider).value ?? const <QuranBookmark>[])
        if (mark.surah == _surah) mark.ayah: mark,
    };
    // Opening a surah is already a place.
    _keep(quran, _current.value);
    final meta = quran.meta;
    return Column(
      children: [
        if (meta != null)
          ValueListenableBuilder(
            valueListenable: _current,
            builder: (context, ayah, _) {
              final ref = surah.ref(ayah.clamp(1, surah.length));
              return Text(
                [
                  l10n.quranPage(settings.number(meta.pageOf(ref))),
                  l10n.quranJuzName(settings.number(meta.juzOf(ref))),
                ].join(' · '),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: context.colors.textSecondary),
              );
            },
          ),
        Expanded(
          child: NotificationListener<ScrollEndNotification>(
            onNotification: (_) {
              // The scrolling can end before its last step is laid out.
              WidgetsBinding.instance
                ..addPostFrameCallback((_) {
                  if (mounted) _rest();
                })
                ..scheduleFrame();
              return false;
            },
            child: SurahView(
              key: _view,
              quran: quran,
              surah: surah,
              anchor: _anchor,
              fontSize: settings.quranReadingFontSize,
              byVerse: settings.quranByVerse,
              bookmarks: marks,
              selected: _selected,
              followed: switch (ref.watch(followedVerseProvider)) {
                final verse? when verse.surah == _surah => verse.ayah,
                _ => null,
              },
              onTap: (ayah) => unawaited(_tap(quran, ayah)),
              onSurah: _open,
            ),
          ),
        ),
      ],
    );
  }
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
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.quranByVerse),
            value: settings.quranByVerse,
            onChanged: (value) => controller
                .change((s) => s.copyWith(quranByVerse: value))
                .ignore(),
          ),
          const SizedBox(height: AppSpacing.unit),
          const ThemeChoice(),
        ],
      ),
    );
  }
}
