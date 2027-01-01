/// Listening: the reciter, and every surah to play or download.
library;

import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/recitation.dart';
import 'package:adhkari/core/recitation_net.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/library/library_screen.dart' show EmptyNote;
import 'package:adhkari/features/listen/downloads.dart';
import 'package:adhkari/features/listen/listen_data.dart';
import 'package:adhkari/features/listen/listen_parts.dart';
import 'package:adhkari/features/listen/mini_player.dart';
import 'package:adhkari/features/listen/recitation_controller.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class ListenScreen extends ConsumerWidget {
  const ListenScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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

    final appBar = AppBar(
      title: Text(l10n.listenTitle),
      actions: [
        IconButton(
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
    final surahs = [for (final n in reading.all) quran.surah(n)];
    final failed = now?.phase == RecitationPhase.failed;

    final head = <Widget>[
      ListGroup(
        children: [
          NavRow(
            icon: AppIcons.listen,
            title: reading.name(language),
            subtitle: [
              l10n.listenReciter,
              reading.style(language),
              if (!reading.timed) l10n.listenUntimed,
            ].join(' · '),
            onTap: () => context.push(AppRoutes.listenReciters),
          ),
        ],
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
                  padding: const EdgeInsetsDirectional.only(bottom: 12),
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
    return NavRow(
      title: '${settings.number(surah.number)}. $name',
      subtitle: downloadText(ref, l10n, status),
      onTap: () => unawaited(
        ref
            .read(recitationProvider.notifier)
            .start(surah: surah.number, reading: reading),
      ),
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

/// Where one surah stands, kept up to date.
SurahDownload watchDownload(WidgetRef ref, int reading, int surah) {
  final (queued, current) = ref.watch(
    downloadsProvider.select(
      (s) => (s.holds(reading, surah), s.isCurrent(reading, surah)),
    ),
  );
  final stored = (ref.watch(storedReadingsProvider).value ?? const [])
      .where((s) => s.reading == reading)
      .firstOrNull;
  return surahDownload(
    file: stored?.surahs.contains(surah) ?? false,
    part: stored?.partial.contains(surah) ?? false,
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
      return l10n.listenPartial;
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
