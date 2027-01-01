/// What is being recited: one surah of one reading, its verse, the repeating of
/// verses, the sleep timer and the controls outside the app. No UI.
library;

import 'dart:async';

import 'package:adhkari/core/audio.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/recitation.dart';
import 'package:adhkari/core/recitation_net.dart';
import 'package:adhkari/core/recitation_store.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/listen/listen_data.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/features/reminders/prayer_planner.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/foundation.dart'
    show ValueListenable, ValueNotifier, immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum RecitationPhase { loading, playing, paused, failed }

/// The sleep timer: minutes, or the end of the surah.
const sleepMinutes = [10, 20, 30, 45, 60];
const sleepAtSurahEnd = -1;

/// The next time an adhan is due, or null.
DateTime? nextAdhan(DateTime now, AppSettings settings) {
  DateTime? next;
  for (final alert in allPrayerAlerts(now, settings)) {
    if (!alert.sound.isAdhan || alert.early || !alert.at.isAfter(now)) {
      continue;
    }
    if (next == null || alert.at.isBefore(next)) next = alert.at;
  }
  return next;
}

@immutable
class Recitation {
  const Recitation({
    required this.reading,
    required this.surah,
    this.phase = RecitationPhase.loading,
    this.problem,
    this.verse,
    this.timings,
    this.plan,
    this.step,
    this.sleep,
    this.speed = 1,
    this.continueNext = true,
    this.offlineFile = false,
    this.planRefused = false,
  });

  final Reading reading;
  final Surah surah;
  final RecitationPhase phase;
  final RecitationProblem? problem;

  /// The verse being recited, when it is followed.
  final int? verse;

  /// Null when the verses cannot be followed.
  final VerseTimings? timings;

  final RepeatPlan? plan;
  final RepeatStep? step;

  /// Null for none.
  final int? sleep;
  final double speed;
  final bool continueNext;

  /// Played from the phone.
  final bool offlineFile;

  /// Repeating was asked for and the verses of this reading are not timed.
  final bool planRefused;

  bool get playing => phase == RecitationPhase.playing;
  bool get followed => timings != null;

  Recitation copyWith({
    RecitationPhase? phase,
    RecitationProblem? Function()? problem,
    int? Function()? verse,
    VerseTimings? Function()? timings,
    RepeatPlan? Function()? plan,
    RepeatStep? Function()? step,
    int? Function()? sleep,
    double? speed,
    bool? continueNext,
    bool? offlineFile,
    bool? planRefused,
  }) => Recitation(
    reading: reading,
    surah: surah,
    phase: phase ?? this.phase,
    problem: problem == null ? this.problem : problem(),
    verse: verse == null ? this.verse : verse(),
    timings: timings == null ? this.timings : timings(),
    plan: plan == null ? this.plan : plan(),
    step: step == null ? this.step : step(),
    sleep: sleep == null ? this.sleep : sleep(),
    speed: speed ?? this.speed,
    continueNext: continueNext ?? this.continueNext,
    offlineFile: offlineFile ?? this.offlineFile,
    planRefused: planRefused ?? this.planRefused,
  );
}

/// How far the sound is. Null for what is not known yet.
typedef RecitationProgress = ({Duration? at, Duration? length});

const _noProgress = (at: null, length: null);

class RecitationController extends Notifier<Recitation?> {
  /// Apart from the state: it changes several times a second.
  final _progress = ValueNotifier<RecitationProgress>(_noProgress);
  ValueListenable<RecitationProgress> get progress => _progress;

  static const _tick = Duration(milliseconds: 200);

  late AudioPlayerBridge _audio;

  /// What was last handed to the player. Null while nothing of this is there.
  AudioSource? _source;

  /// Grows with every start and stop, so that a slow one gives up.
  int _run = 0;

  Timer? _ticker;
  Timer? _sleep;
  Timer? _adhan;

  /// After a jump the player may still say where it was.
  Duration? _jumpedTo;
  int _waited = 0;
  bool _lengthChecked = false;
  Duration? _length;
  bool _reading = false;
  NowPlaying? _shown;

  @override
  Recitation? build() {
    _audio = ref.watch(audioProvider);
    _audio.status.addListener(_onStatus);
    _audio.onCommand = _onCommand;
    _audio.onSeek = (to) => unawaited(seek(to));
    ref.listen(recitationsEnabledProvider, (_, on) {
      if (!on) stop();
    });
    ref.onDispose(() {
      _audio.status.removeListener(_onStatus);
      _audio.onCommand = null;
      _audio.onSeek = null;
      _cancelTimers();
    });
    return null;
  }

  /// Plays [surah] from [verse], or repeats by [plan]. Without a [reading], the
  /// chosen one.
  Future<void> start({
    required int surah,
    int verse = 1,
    RepeatPlan? plan,
    Reading? reading,
  }) async {
    if (!ref.read(recitationsEnabledProvider)) return;
    final run = ++_run;
    final sleep = state?.sleep;
    _silence();
    final quran = await ref.read(quranProvider.future);
    final catalog = await ref.read(recitationCatalogProvider.future);
    final prefs = await readRecitationPrefs(ref.read(databaseProvider));
    final store = await ref.read(recitationStoreProvider.future);
    if (run != _run) return;
    final chosen = reading ?? catalog.byId(prefs.reading) ?? catalog.fallback;
    var now = Recitation(
      reading: chosen,
      surah: quran.surah(surah),
      speed: prefs.speed,
      continueNext: prefs.continueNext,
      sleep: sleep,
      plan: plan,
      verse: plan?.from ?? verse,
    );
    if (!chosen.has(surah)) {
      _fail(now, RecitationProblem.missing);
      return;
    }
    state = now;
    _publish();

    final local = store.has(chosen.id, surah)
        ? store.audio(chosen.id, surah)
        : null;
    final AudioSource source;
    final VerseTimings? timings;
    try {
      timings = await _timings(store, chosen, now.surah);
      source = local != null
          ? AudioSource.file(local.path)
          : AudioSource.url(
              '${await ref.read(recitationTransportProvider).resolve(chosen.audioUrl(surah))}',
            );
    } on RecitationException catch (e) {
      if (run == _run) _fail(now, e.problem);
      return;
    }
    if (run != _run) return;

    final repeat = timings == null ? null : plan;
    now = now.copyWith(
      phase: RecitationPhase.playing,
      timings: () => timings,
      plan: () => repeat,
      step: () => repeat?.first,
      verse: () => timings == null ? null : (repeat?.from ?? verse),
      offlineFile: local != null,
      planRefused: plan != null && repeat == null,
    );
    state = now;
    _source = source;
    _lengthChecked = false;
    final from = repeat?.from ?? verse;
    // From the very start with what is recited before the first verse.
    await _play(
      timings == null || (repeat == null && from <= 1)
          ? Duration.zero
          : timings.startOf(from),
    );
  }

  /// The times of the verses, or null to play without following. Throws only
  /// when nothing can be reached and the audio is not on the phone either.
  Future<VerseTimings?> _timings(
    RecitationStore store,
    Reading reading,
    Surah surah,
  ) async {
    if (!reading.timed) return null;
    final stored = store.times(reading.id, surah.number);
    if (stored != null) {
      return VerseTimings.parse(stored, verses: surah.length);
    }
    try {
      final json = await ref
          .read(recitationTransportProvider)
          .text(reading.timingUrl(surah.number));
      if (store.has(reading.id, surah.number)) {
        store.saveTimes(reading.id, surah.number, json);
      }
      return VerseTimings.parse(json, verses: surah.length);
    } on RecitationException {
      return null;
    }
  }

  Future<void> _play(Duration from) async {
    final source = _source;
    final now = state;
    if (source == null || now == null) return;
    _jumpedTo = from > Duration.zero ? from : null;
    _waited = 0;
    final playing = _audio.play(
      source,
      from: from,
      speed: now.speed,
      volume: now.step?.silent ?? false ? 0 : 1,
    );
    _startTicking();
    _watchAdhan();
    _publish();
    await playing;
  }

  void _startTicking() {
    _ticker?.cancel();
    _ticker = Timer.periodic(_tick, (_) => unawaited(_follow()));
  }

  Future<void> _follow() async {
    var now = state;
    final timings = now?.timings;
    if (now == null || !now.playing || _reading) return;
    final run = _run;
    _reading = true;
    try {
      if (!_lengthChecked) {
        final length = await _audio.duration();
        if (run != _run) return;
        // A stream may not say its length: followed all the same.
        final known = length != null && length > Duration.zero;
        _lengthChecked = known;
        _length = known ? length : null;
        if (timings != null && known && !timings.fits(length)) {
          // Times of another recording: play on, follow nothing.
          final repeating = state?.plan != null;
          state = state?.copyWith(
            timings: () => null,
            verse: () => null,
            plan: () => null,
            step: () => null,
            planRefused: repeating,
          );
          await _audio.setVolume(1);
          await _audio.seek(Duration.zero);
          _progress.value = (at: null, length: length);
          _publish();
          return;
        }
      }
      final at = await _audio.position();
      now = state;
      if (run != _run || at == null || now == null || !now.playing) return;
      final target = _jumpedTo;
      if (target != null) {
        final there =
            at >= target - const Duration(milliseconds: 1500) &&
            at <= target + const Duration(seconds: 3);
        if (!there && ++_waited < 15) return;
        _jumpedTo = null;
      }
      _showProgress(at);
      if (timings == null) return;
      final step = now.step;
      if (step != null) {
        if (at >=
            timings.endOf(step.verse) - const Duration(milliseconds: 80)) {
          await _advance(at);
        }
        return;
      }
      final verse = timings.verseAt(at);
      if (verse != now.verse) state = now.copyWith(verse: () => verse);
    } finally {
      _reading = false;
    }
  }

  void _showProgress(Duration? at) => _progress.value = (
    at: at,
    length: recitationLength(_length, state?.timings),
  );

  /// To where the bar was dragged, in the app or outside it.
  Future<void> seek(Duration to) async {
    final now = state;
    if (now == null ||
        _source == null ||
        now.phase == RecitationPhase.loading) {
      return;
    }
    final (:at, :verse) = seekTarget(
      to,
      length: recitationLength(_length, now.timings),
      timings: now.timings,
      plan: now.plan,
    );
    state = now.copyWith(
      verse: () => verse,
      step: () => now.plan == null || verse == null
          ? null
          : RepeatStep(verse, round: now.step!.round),
    );
    _jumpedTo = at;
    _waited = 0;
    _showProgress(at);
    await _audio.setVolume(1);
    await _audio.seek(at);
  }

  /// The next step of the repeating. [at] is null when the file has ended.
  Future<void> _advance(Duration? at) async {
    final now = state!;
    final next = now.plan!.after(now.step!);
    if (next == null) {
      stop();
      return;
    }
    state = now.copyWith(step: () => next, verse: () => next.verse);
    final target = now.timings!.startOf(next.verse);
    if (at == null) {
      await _play(target);
      return;
    }
    await _audio.setVolume(next.silent ? 0 : 1);
    // Verses that follow each other need no jump.
    if (at < target - const Duration(milliseconds: 250) ||
        at > target + const Duration(milliseconds: 400)) {
      _jumpedTo = target;
      _waited = 0;
      _showProgress(target);
      await _audio.seek(target);
    }
  }

  Future<void> pause() async {
    if (state?.playing != true) return;
    state = state!.copyWith(phase: RecitationPhase.paused);
    _adhan?.cancel();
    _publish();
    await _audio.pause();
  }

  Future<void> resume() async {
    final now = state;
    if (now == null) return;
    if (now.phase == RecitationPhase.failed) {
      await start(
        surah: now.surah.number,
        verse: now.verse ?? 1,
        plan: now.plan,
        reading: now.reading,
      );
      return;
    }
    if (now.phase != RecitationPhase.paused) return;
    state = now.copyWith(phase: RecitationPhase.playing);
    _watchAdhan();
    _publish();
    await _audio.resume();
  }

  Future<void> toggle() => state?.playing ?? false ? pause() : resume();

  void stop() {
    _run++;
    final was = _source != null || state != null;
    _silence();
    _sleep?.cancel();
    state = null;
    if (was) _publish();
  }

  /// Ends the sound and its timers, keeping what is shown.
  void _silence() {
    _ticker?.cancel();
    _adhan?.cancel();
    final had = _source != null;
    _source = null;
    _length = null;
    _progress.value = _noProgress;
    if (had) unawaited(_audio.stop());
  }

  void _cancelTimers() {
    _ticker?.cancel();
    _adhan?.cancel();
    _sleep?.cancel();
  }

  Future<void> nextSurah() => _surahBy((r, n) => r.after(n));
  Future<void> previousSurah() => _surahBy((r, n) => r.before(n));

  Future<void> _surahBy(int? Function(Reading, int) other) async {
    final now = state;
    if (now == null) return;
    final surah = other(now.reading, now.surah.number);
    if (surah == null) return;
    await start(surah: surah, reading: now.reading);
  }

  Future<void> nextVerse() => _verseBy(1);
  Future<void> previousVerse() => _verseBy(-1);

  /// Within the range while repeating, within the surah otherwise.
  Future<void> _verseBy(int by) async {
    final now = state;
    final timings = now?.timings;
    if (now == null || timings == null) return;
    final plan = now.plan;
    final verse = ((now.verse ?? 1) + by).clamp(
      plan?.from ?? 1,
      plan?.to ?? timings.count,
    );
    final target = timings.startOf(verse);
    state = now.copyWith(
      verse: () => verse,
      step: () =>
          plan == null ? null : RepeatStep(verse, round: now.step!.round),
    );
    _jumpedTo = target;
    _waited = 0;
    _showProgress(target);
    await _audio.setVolume(1);
    await _audio.seek(target);
  }

  Future<void> setSpeed(double speed) async {
    state = state?.copyWith(speed: speed);
    await changeRecitationPrefs(
      ref.read(databaseProvider),
      (p) => p.copyWith(speed: speed),
    );
    // On Android a new speed would start a paused player.
    if (state?.playing ?? false) await _audio.setSpeed(speed);
  }

  Future<void> setContinue(bool on) async {
    state = state?.copyWith(continueNext: on);
    await changeRecitationPrefs(
      ref.read(databaseProvider),
      (p) => p.copyWith(continueNext: on),
    );
  }

  /// Minutes, [sleepAtSurahEnd] or null for none.
  void setSleep(int? choice) {
    _sleep?.cancel();
    if (state == null) return;
    state = state!.copyWith(sleep: () => choice);
    if (choice != null && choice > 0) {
      _sleep = Timer(Duration(minutes: choice), () {
        state = state?.copyWith(sleep: () => null);
        unawaited(pause());
      });
    }
  }

  /// Remembers [reading] and goes on with it from the same place.
  Future<void> choose(Reading reading) async {
    await changeRecitationPrefs(
      ref.read(databaseProvider),
      (p) => p.copyWith(reading: reading.id),
    );
    final now = state;
    if (now == null || now.reading.id == reading.id) return;
    await start(
      surah: now.surah.number,
      verse: now.verse ?? 1,
      plan: now.plan,
      reading: reading,
    );
  }

  /// The adhan wins over the recitation: a phone that sounds it as a
  /// notification does not stop other sound by itself.
  void _watchAdhan() {
    _adhan?.cancel();
    final time = ref.read(clockProvider)();
    final next = nextAdhan(time, ref.read(settingsProvider));
    if (next != null) {
      _adhan = Timer(next.difference(time), () => unawaited(pause()));
    }
  }

  void _fail(Recitation now, RecitationProblem problem) {
    _silence();
    state = now.copyWith(phase: RecitationPhase.failed, problem: () => problem);
    _publish();
  }

  void _onStatus() {
    final status = _audio.status.value;
    final now = state;
    if (_source == null || now == null) return;
    if (status.source != _source) {
      // Something else took the player over, or stopped it.
      _run++;
      _source = null;
      _length = null;
      _progress.value = _noProgress;
      _cancelTimers();
      state = null;
      _publish();
      return;
    }
    switch (status.state) {
      case AudioState.paused when now.playing:
        state = now.copyWith(phase: RecitationPhase.paused);
        _publish();
      case AudioState.failed:
        _fail(
          now,
          now.offlineFile
              ? RecitationProblem.failed
              : RecitationProblem.offline,
        );
      case AudioState.completed:
        unawaited(_completed());
      default:
    }
  }

  Future<void> _completed() async {
    final now = state!;
    if (now.plan != null) {
      // The file may end just as a jump back was asked for: that step has
      // not been heard yet.
      final asked = _jumpedTo;
      await (asked == null ? _advance(null) : _play(asked));
      return;
    }
    final next = now.reading.after(now.surah.number);
    if (now.sleep == sleepAtSurahEnd || !now.continueNext || next == null) {
      stop();
      return;
    }
    await start(surah: next, reading: now.reading);
  }

  void _onCommand(String command) {
    unawaited(switch (command) {
      'play' => resume(),
      'pause' => pause(),
      'next' => nextSurah(),
      'previous' => previousSurah(),
      _ => Future(stop),
    });
  }

  /// Tells the controls outside the app, when what they show changed.
  void _publish() {
    final now = state;
    NowPlaying? shown;
    if (now != null && now.phase != RecitationPhase.failed) {
      final settings = ref.read(settingsProvider);
      final l10n = lookupAppLocalizations(settings.language.locale);
      shown = NowPlaying(
        title: l10n.quranSurahName(
          surahTitle(settings, now.surah.name, now.surah.latinName),
        ),
        subtitle: now.reading.name(settings.language.code),
        playing: now.phase != RecitationPhase.paused,
        close: l10n.listenClose,
        duration: recitationLength(null, now.timings),
      );
    }
    if (shown == _shown) return;
    _shown = shown;
    unawaited(_audio.media(shown));
  }
}

final recitationProvider = NotifierProvider<RecitationController, Recitation?>(
  RecitationController.new,
);

/// The verse being recited, for the reader to mark and keep in view.
final playingVerseProvider = Provider<VerseRef?>((ref) {
  final now = ref.watch(recitationProvider);
  final verse = now?.verse;
  if (now == null || verse == null || !now.followed) return null;
  return VerseRef(now.surah.number, verse);
});
