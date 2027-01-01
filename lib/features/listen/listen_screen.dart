/// Listening: the reciter, and every surah to play or download.
library;

import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/recitation.dart';
import 'package:adhkari/core/recitation_net.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/library/library_screen.dart' show EmptyNote;
import 'package:adhkari/features/listen/downloads.dart';
import 'package:adhkari/features/listen/listen_data.dart';
import 'package:adhkari/features/listen/listen_parts.dart';
import 'package:adhkari/features/listen/mini_player.dart';
import 'package:adhkari/features/listen/reciter_choice.dart';
import 'package:adhkari/features/listen/recitation_controller.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class ListenScreen extends ConsumerStatefulWidget {
  const ListenScreen({super.key});

  @override
  ConsumerState<ListenScreen> createState() => _ListenScreenState();
}

class _ListenScreenState extends ConsumerState<ListenScreen> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final language = settings.language.code;
    final quran = ref.watch(quranProvider).value;
    final catalog = ref.watch(recitationCatalogProvider).value;
    final prefs = ref.watch(recitationPrefsProvider).value;
    final now = ref.watch(recitationProvider);
    final reading = catalog == null || prefs == null
        ? null
        : catalog.byId(prefs.reading) ?? catalog.fallback;

    // Beside the title when there is room, first in the list when not.
    final below =
        hasLargeText(context) || MediaQuery.sizeOf(context).width < 340;
    final reciters = TopAction(
      icon: AppIcons.reciters,
      label: l10n.listenReciters,
      onPressed: () => context.push(AppRoutes.listenReciters),
    );
    final appBar = AppBar(
      title: Text(l10n.listenTitle),
      actionsPadding: const EdgeInsetsDirectional.only(end: AppSpacing.unit),
      actions: [
        if (!below) ...[reciters, const SizedBox(width: 4)],
        IconButton.filledTonal(
          tooltip: l10n.listenDownloads,
          icon: const Icon(AppIcons.download),
          onPressed: () => context.push(AppRoutes.listenDownloads),
        ),
      ],
    );
    if (quran == null || reading == null) {
      return Scaffold(
        appBar: appBar,
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final surahs = surahsMatching([
      for (final n in reading.all) quran.surah(n),
    ], _query.text);
    final failed = now?.phase == RecitationPhase.failed;

    final head = <Widget>[
      if (below)
        Align(alignment: AlignmentDirectional.centerEnd, child: reciters),
      ChosenReciterCard(
        reading,
        language: language,
        details: [if (!reading.timed) l10n.listenUntimed],
        onTap: () => context.push(AppRoutes.listenReciters),
      ),
      if (failed)
        ListenNote(
          listenProblemText(l10n, now!.problem),
          actions: [
            TextButton(
              onPressed: () =>
                  unawaited(ref.read(recitationProvider.notifier).resume()),
              child: Text(l10n.listenRetry),
            ),
            if (now.problem == RecitationProblem.offline)
              TextButton(
                onPressed: () => context.push(AppRoutes.listenDownloads),
                child: Text(l10n.listenDownloads),
              ),
          ],
        ),
      OutlinedButton.icon(
        icon: const Icon(AppIcons.download, size: AppIconSize.inline),
        label: Text(l10n.listenDownloadAll, textAlign: TextAlign.center),
        onPressed: () => unawaited(
          askDownload(context, reading, reading.all, l10n.listenDownloadAll),
        ),
      ),
      AppSearchField(
        controller: _query,
        hint: l10n.listenSearchSurah,
        clearTooltip: l10n.clearSearch,
        onChanged: (_) => setState(() {}),
      ),
      if (surahs.isEmpty) EmptyNote(l10n.noResults, icon: AppIcons.noResults),
    ];

    return Scaffold(
      appBar: appBar,
      body: WithMiniPlayer(
        child: Builder(
          builder: (context) => ListView.builder(
            padding: EdgeInsetsDirectional.fromSTEB(
              AppSpacing.screenMargin,
              AppSpacing.unit,
              AppSpacing.screenMargin,
              AppSpacing.unit * 2 + MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: head.length + surahs.length + 1,
            itemBuilder: (context, i) {
              if (i < head.length) {
                return Padding(
                  padding: const EdgeInsetsDirectional.only(
                    bottom: AppSpacing.gap,
                  ),
                  child: head[i],
                );
              }
              if (i == head.length + surahs.length) {
                return EmptyNote(l10n.listenCredit);
              }
              return _SurahRow(reading, surahs[i - head.length]);
            },
          ),
        ),
      ),
    );
  }
}

class _SurahRow extends ConsumerWidget {
  const _SurahRow(this.reading, this.surah);

  final Reading reading;
  final Surah surah;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final name = surahTitle(settings, surah.name, surah.latinName);
    final status = watchDownload(ref, reading.id, surah.number);
    final playing = ref.watch(
      recitationProvider.select(
        (s) => (s?.playing ?? false) && s!.surah.number == surah.number,
      ),
    );
    return NavRow(
      icon: playing ? AppIcons.pause : AppIcons.play,
      title: '${settings.number(surah.number)}. $name',
      subtitle: downloadText(ref, l10n, status),
      onTap: () {
        final controller = ref.read(recitationProvider.notifier);
        unawaited(
          playing
              ? controller.pause()
              : controller.start(surah: surah.number, reading: reading),
        );
      },
      trailing: switch (status) {
        SurahDownload.done => ExcludeSemantics(
          child: Icon(AppIcons.checkCircle, color: context.colors.gold),
        ),
        SurahDownload.queued || SurahDownload.downloading => IconButton(
          tooltip: '${l10n.listenCancel}: $name',
          icon: const Icon(AppIcons.close),
          onPressed: () => unawaited(
            ref
                .read(downloadsProvider.notifier)
                .cancel(reading.id, surah.number),
          ),
        ),
        _ => IconButton(
          tooltip: l10n.listenDownloadSurah(name),
          icon: const Icon(AppIcons.download),
          onPressed: () => unawaited(
            askDownload(context, reading, [
              surah.number,
            ], l10n.listenDownloadSurah(name)),
          ),
        ),
      },
    );
  }
}

/// The surahs whose number or name matches [query].
List<Surah> surahsMatching(List<Surah> surahs, String query) {
  final wanted = normalizeForSearch(query.trim());
  if (wanted.isEmpty) return surahs;
  final number = parseNumber(query);
  return [
    for (final surah in surahs)
      if (number != null
          ? surah.number == number
          : normalizeForSearch('${surah.name} ${surah.latinName ?? ''}')
                .contains(wanted))
        surah,
  ];
}

/// Where one surah stands, kept up to date.
SurahDownload watchDownload(WidgetRef ref, int reading, int surah) {
  // What waits behind a failure is stopped, not waiting.
  final (queued, current, halted) = ref.watch(
    downloadsProvider.select((s) {
      final held = s.holds(reading, surah);
      final halted = held && s.problem != null;
      return (held && !halted, s.isCurrent(reading, surah), halted);
    }),
  );
  final stored = (ref.watch(storedReadingsProvider).value ?? const [])
      .where((s) => s.reading == reading)
      .firstOrNull;
  return surahDownload(
    file: stored?.surahs.contains(surah) ?? false,
    part: halted || (stored?.partial.contains(surah) ?? false),
    queued: queued,
    current: current,
  );
}

/// The words for [status], or null for nothing to say.
String? downloadText(
  WidgetRef ref,
  AppLocalizations l10n,
  SurahDownload status,
) {
  switch (status) {
    case SurahDownload.none:
      return null;
    case SurahDownload.done:
      return l10n.listenDownloaded;
    case SurahDownload.queued:
      return l10n.listenQueued;
    case SurahDownload.partial:
      return l10n.listenStopped;
    case SurahDownload.downloading:
      final percent = ref.watch(
        downloadsProvider.select(
          (s) => s.total == 0 ? 0 : s.received * 100 ~/ s.total,
        ),
      );
      return l10n.listenDownloading(
        ref.watch(settingsProvider).number(percent),
      );
  }
}
