/// What is on the phone, what is on the way, and removing it.
library;

import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/recitation.dart';
import 'package:adhkari/core/recitation_net.dart';
import 'package:adhkari/core/recitation_store.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/library/library_screen.dart' show EmptyNote;
import 'package:adhkari/features/listen/downloads.dart';
import 'package:adhkari/features/listen/listen_data.dart';
import 'package:adhkari/features/listen/listen_parts.dart';
import 'package:adhkari/features/listen/listen_screen.dart';
import 'package:adhkari/features/listen/mini_player.dart';
import 'package:adhkari/features/listen/recitation_controller.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class DownloadsScreen extends ConsumerStatefulWidget {
  const DownloadsScreen({super.key});

  @override
  ConsumerState<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends ConsumerState<DownloadsScreen> {
  /// The reading whose surahs are shown.
  int? _open;

  Future<void> _delete(int reading, String name, [int? surah]) async {
    final l10n = AppLocalizations.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        content: Text(l10n.listenDeleteAsk(name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.listenCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.listenDelete),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await ref.read(downloadsProvider.notifier).delete(reading, surah);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final language = settings.language.code;
    final theme = Theme.of(context).textTheme;
    final quran = ref.watch(quranProvider).value;
    final catalog = ref.watch(recitationCatalogProvider).value;
    final stored = ref.watch(storedReadingsProvider).value;
    final downloads = ref.watch(downloadsProvider);

    String nameOf(int surah) {
      final s = quran!.surah(surah);
      return l10n.quranSurahName(surahTitle(settings, s.name, s.latinName));
    }

    Widget body() {
      if (quran == null || catalog == null || stored == null) {
        return const Center(child: CircularProgressIndicator());
      }
      final job = downloads.queue.firstOrNull;
      final rows = <Widget>[
        Text(l10n.listenDownloadsNote, style: theme.bodySmall),
        const SizedBox(height: 12),
        if (downloads.problem != null)
          ListenNote(
            downloads.problem == RecitationProblem.offline
                ? l10n.listenDownloadOffline
                : l10n.listenDownloadFailed,
            actions: [
              TextButton(
                onPressed: () =>
                    unawaited(ref.read(downloadsProvider.notifier).retry()),
                child: Text(l10n.listenResume),
              ),
            ],
          ),
        if (job != null)
          _Progress(
            title: '${nameOf(job.surah)} · ${job.reading.name(language)}',
            waiting: downloads.queue.length - 1,
            onCancel: () => unawaited(
              ref.read(downloadsProvider.notifier).cancel(job.reading.id),
            ),
          ),
        if (stored.isEmpty && job == null)
          EmptyNote(l10n.listenStoredNone, icon: AppIcons.download),
        for (final entry in stored) ..._reading(entry, catalog, quran, nameOf),
      ];
      return Builder(
        builder: (context) => ListView.builder(
          padding: EdgeInsetsDirectional.fromSTEB(
            AppSpacing.screenMargin,
            AppSpacing.unit,
            AppSpacing.screenMargin,
            AppSpacing.unit * 2 + MediaQuery.paddingOf(context).bottom,
          ),
          itemCount: rows.length,
          itemBuilder: (context, i) => rows[i],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.listenDownloads)),
      body: WithMiniPlayer(child: body()),
    );
  }

  List<Widget> _reading(
    StoredReading entry,
    ReadingCatalog catalog,
    QuranText quran,
    String Function(int) nameOf,
  ) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final language = settings.language.code;
    final reading = catalog.byId(entry.reading);
    final name = reading?.name(language) ?? '${entry.reading}';
    final open = _open == entry.reading;
    final count = entry.surahs.length;
    return [
      const SizedBox(height: 12),
      ListGroup(
        children: [
          NavRow(
            title: name,
            subtitle: [
              if (reading != null) reading.style(language),
              l10n.listenSurahs(count, settings.number(count)),
              l10n.listenSize(sizeText(settings, entry.bytes)),
            ].join(' · '),
            trailing: IconButton(
              tooltip: '${l10n.listenDelete}: $name',
              icon: const Icon(AppIcons.trash),
              onPressed: () => unawaited(_delete(entry.reading, name)),
            ),
          ),
          NavRow(
            title: l10n.listenShowSurahs,
            trailing: Icon(open ? AppIcons.collapse : AppIcons.expand),
            onTap: () => setState(() => _open = open ? null : entry.reading),
          ),
        ],
      ),
      if (open)
        for (final surah in [...entry.surahs, ...entry.partial]..sort())
          _StoredRow(
            entry.reading,
            surah,
            title: nameOf(surah),
            onPlay: reading == null || !entry.surahs.contains(surah)
                ? null
                : () => unawaited(
                    ref
                        .read(recitationProvider.notifier)
                        .start(surah: surah, reading: reading),
                  ),
            onResume: reading == null
                ? null
                : () => unawaited(
                    ref.read(downloadsProvider.notifier).add(reading, [surah]),
                  ),
            onDelete: () =>
                unawaited(_delete(entry.reading, nameOf(surah), surah)),
          ),
    ];
  }
}

class _StoredRow extends ConsumerWidget {
  const _StoredRow(
    this.reading,
    this.surah, {
    required this.title,
    required this.onPlay,
    required this.onResume,
    required this.onDelete,
  });

  final int reading;
  final int surah;
  final String title;
  final VoidCallback? onPlay;
  final VoidCallback? onResume;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final status = watchDownload(ref, reading, surah);
    return Row(
      children: [
        Expanded(
          child: NavRow(
            title: title,
            subtitle: downloadText(ref, l10n, status),
            onTap: onPlay,
            trailing: const SizedBox.shrink(),
          ),
        ),
        if (status == SurahDownload.partial && onResume != null)
          IconButton(
            tooltip: '${l10n.listenResume}: $title',
            icon: const Icon(AppIcons.download),
            onPressed: onResume,
          ),
        IconButton(
          tooltip: '${l10n.listenDelete}: $title',
          icon: const Icon(AppIcons.trash),
          onPressed: onDelete,
        ),
      ],
    );
  }
}

class _Progress extends ConsumerWidget {
  const _Progress({
    required this.title,
    required this.waiting,
    required this.onCancel,
  });

  final String title;
  final int waiting;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final (received, total) = ref.watch(
      downloadsProvider.select((s) => (s.received, s.total)),
    );
    final part = total == 0 ? 0.0 : received / total;
    // The note above says why it stopped: nothing here may claim it goes on.
    final stopped = ref.watch(
      downloadsProvider.select((s) => s.problem != null),
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title),
          const SizedBox(height: AppSpacing.unit),
          if (!stopped)
            LinearProgressIndicator(value: part, semanticsLabel: title),
          const SizedBox(height: AppSpacing.unit / 2),
          Text(
            [
              if (stopped)
                l10n.listenPartial
              else
                l10n.listenDownloading(settings.number((part * 100).floor())),
              if (waiting > 0)
                '${l10n.listenQueued}: ${l10n.listenSurahs(waiting, settings.number(waiting))}',
            ].join(' · '),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: onCancel,
              child: Text(l10n.listenCancel),
            ),
          ),
        ],
      ),
    );
  }
}
