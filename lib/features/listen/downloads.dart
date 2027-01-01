/// Downloading surahs, one after another, only when the user asks. It goes on
/// while the app runs; what a failure or a closed app leaves half done is
/// continued when asked again.
library;

import 'dart:async';

import 'package:adhkari/features/listen/listen_data.dart';
import 'package:adhkari/core/recitation.dart';
import 'package:adhkari/core/recitation_net.dart';
import 'package:adhkari/core/recitation_store.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

typedef SurahJob = ({Reading reading, int surah});

@immutable
class DownloadsState {
  const DownloadsState({
    this.queue = const [],
    this.received = 0,
    this.total = 0,
    this.problem,
    this.changes = 0,
  });

  /// What waits, the one being downloaded first.
  final List<SurahJob> queue;

  /// The bytes of the one being downloaded.
  final int received;
  final int total;

  /// Why it stopped. The queue is kept, to be continued.
  final RecitationProblem? problem;

  /// Grows whenever the files on the phone changed.
  final int changes;

  SurahJob? get current => problem == null ? queue.firstOrNull : null;

  bool holds(int reading, int surah) =>
      queue.any((job) => job.reading.id == reading && job.surah == surah);

  bool isCurrent(int reading, int surah) =>
      current?.reading.id == reading && current?.surah == surah;

  DownloadsState copyWith({
    List<SurahJob>? queue,
    int? received,
    int? total,
    RecitationProblem? Function()? problem,
    bool changed = false,
  }) => DownloadsState(
    queue: queue ?? this.queue,
    received: received ?? this.received,
    total: total ?? this.total,
    problem: problem == null ? this.problem : problem(),
    changes: changed ? changes + 1 : changes,
  );
}

class Downloads extends Notifier<DownloadsState> {
  bool _working = false;

  /// Grows when the one being downloaded is taken off the queue.
  int _cancel = 0;

  @override
  DownloadsState build() {
    ref.listen(recitationsEnabledProvider, (_, on) {
      if (!on) _halt();
    });
    return const DownloadsState();
  }

  /// Listening was switched off: nothing more is fetched. What is on the phone
  /// stays, half of a surah too.
  void _halt() {
    _cancel++;
    _halted = true;
    state = state.copyWith(queue: const [], problem: () => null, changed: true);
  }

  bool _halted = false;

  /// The bytes still to fetch of [surahs], or a [RecitationException].
  Future<int> sizeOf(Reading reading, List<int> surahs) async {
    final store = await ref.read(recitationStoreProvider.future);
    final transport = ref.read(recitationTransportProvider);
    final waiting = [
      for (final n in surahs)
        if (!store.has(reading.id, n)) n,
    ];
    var sum = 0;
    // A few at a time: kind to the server, and a whole Quran takes seconds.
    for (var i = 0; i < waiting.length; i += 4) {
      final sizes = await Future.wait([
        for (final n in waiting.skip(i).take(4))
          transport.size(reading.audioUrl(n)),
      ]);
      for (final (j, size) in sizes.indexed) {
        final n = waiting[i + j];
        final have = store.hasPart(reading.id, n)
            ? store.part(reading.id, n)!.lengthSync()
            : 0;
        sum += size > have ? size - have : size;
      }
    }
    return sum;
  }

  Future<void> add(Reading reading, List<int> surahs) async {
    if (!ref.read(recitationsEnabledProvider)) return;
    _halted = false;
    final store = await ref.read(recitationStoreProvider.future);
    state = state.copyWith(
      problem: () => null,
      queue: [
        ...state.queue,
        for (final n in surahs)
          if (reading.has(n) &&
              !store.has(reading.id, n) &&
              !state.holds(reading.id, n))
            (reading: reading, surah: n),
      ],
    );
    unawaited(_work(store));
  }

  /// Goes on after a failure.
  Future<void> retry() async {
    state = state.copyWith(problem: () => null);
    await _work(await ref.read(recitationStoreProvider.future));
  }

  /// Takes a reading, or one surah of it, off the queue. What was half there
  /// goes too: the user said no.
  Future<void> cancel(int reading, [int? surah]) async {
    final store = await ref.read(recitationStoreProvider.future);
    bool goes(SurahJob job) =>
        job.reading.id == reading && (surah == null || job.surah == surah);
    final dropped = state.queue.where(goes).toList();
    final current = state.queue.firstOrNull;
    if (current != null && goes(current)) _cancel++;
    state = state.copyWith(
      queue: [...state.queue.where((job) => !goes(job))],
      problem: state.queue.every(goes) ? () => null : null,
    );
    for (final job in dropped) {
      // The one being written is removed when its download has stopped.
      if (!_working || job != current) {
        if (!store.has(reading, job.surah)) store.delete(reading, job.surah);
      }
    }
    state = state.copyWith(changed: true);
  }

  /// Removes what is on the phone.
  Future<void> delete(int reading, [int? surah]) async {
    await cancel(reading, surah);
    final store = await ref.read(recitationStoreProvider.future);
    store.delete(reading, surah);
    state = state.copyWith(changed: true);
  }

  Future<void> _work(RecitationStore store) async {
    if (_working) return;
    _working = true;
    final transport = ref.read(recitationTransportProvider);
    try {
      while (state.queue.isNotEmpty && state.problem == null) {
        final job = state.queue.first;
        final run = _cancel;
        final (:reading, :surah) = job;
        state = state.copyWith(received: 0, total: 0);
        try {
          if (store.folder == null) {
            throw const RecitationException(RecitationProblem.failed);
          }
          await _times(store, transport, reading, surah);
          var shown = 0;
          await transport.download(
            reading.audioUrl(surah),
            store.part(reading.id, surah)!,
            cancelled: () => run != _cancel,
            onBytes: (received, total) {
              // Not a new state for every packet.
              if (received - shown < total / 100 && received < total) return;
              shown = received;
              state = state.copyWith(received: received, total: total);
            },
          );
          if (run != _cancel) {
            _drop(store, reading.id, surah);
            continue;
          }
          store.finish(reading.id, surah);
          state = state.copyWith(
            queue: [...state.queue.where((other) => other != job)],
            changed: true,
          );
        } on RecitationException catch (e) {
          if (run != _cancel) {
            _drop(store, reading.id, surah);
            continue;
          }
          state = state.copyWith(problem: () => e.problem, changed: true);
        }
      }
    } finally {
      _working = false;
    }
  }

  /// Removes what a cancelled download left, once nothing writes it any more.
  void _drop(RecitationStore store, int reading, int surah) {
    if (_halted) return;
    store.delete(reading, surah);
    // What is listed as on the phone was read before this file went.
    state = state.copyWith(changed: true);
  }

  /// The times of the verses come along, to follow without a connection. A
  /// download does not fail for want of them unless nothing can be reached.
  Future<void> _times(
    RecitationStore store,
    RecitationTransport transport,
    Reading reading,
    int surah,
  ) async {
    if (!reading.timed || store.times(reading.id, surah) != null) return;
    try {
      store.saveTimes(
        reading.id,
        surah,
        await transport.text(reading.timingUrl(surah)),
      );
    } on RecitationException catch (e) {
      if (e.problem == RecitationProblem.offline) rethrow;
    }
  }
}

final downloadsProvider = NotifierProvider<Downloads, DownloadsState>(
  Downloads.new,
);

/// What is on the phone, read again after each change.
final storedReadingsProvider = FutureProvider<List<StoredReading>>((ref) async {
  ref.watch(downloadsProvider.select((s) => s.changes));
  return (await ref.watch(recitationStoreProvider.future)).stored();
});
