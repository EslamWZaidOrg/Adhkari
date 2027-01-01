/// The full player and the choices of "memorize with me".
library;

import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/quran.dart';
import 'package:adhkari/core/recitation.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/listen/listen_data.dart';
import 'package:adhkari/features/listen/listen_parts.dart';
import 'package:adhkari/features/listen/reciter_avatar.dart';
import 'package:adhkari/features/listen/recitation_controller.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Leaves the sheet and opens the list of reciters.
void _openReciters(BuildContext context) {
  final router = GoRouter.of(context);
  Navigator.pop(context);
  unawaited(router.push<void>(AppRoutes.listenReciters));
}

class PlayerPanel extends ConsumerWidget {
  const PlayerPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(recitationProvider);
    if (now == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(recitationProvider.notifier);
    final language = settings.language.code;
    final step = now.step;
    final plan = now.plan;

    void run(Future<void> Function() action) => unawaited(action());

    final status = switch (now.phase) {
      RecitationPhase.failed => listenProblemText(l10n, now.problem),
      RecitationPhase.loading => l10n.listenLoading,
      _ when plan != null && step != null => [
        l10n.quranVerse(settings.number(step.verse)),
        l10n.listenRepeating(
          settings.number(step.time),
          settings.number(plan.verseTimes),
        ),
        if (step.silent) l10n.listenYourTurn,
      ].join(' · '),
      _ when now.verse != null => l10n.quranVerse(settings.number(now.verse!)),
      _ => null,
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.quranSurahName(
              surahTitle(settings, now.surah.name, now.surah.latinName),
            ),
            style: theme.headlineSmall,
            textAlign: TextAlign.center,
          ),
        ),
        if (status != null)
          Semantics(
            liveRegion: now.phase == RecitationPhase.failed,
            child: Text(
              status,
              style: theme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ),
        if (!now.followed && now.phase == RecitationPhase.playing)
          Text(
            now.planRefused ? l10n.listenRepeatUntimed : l10n.listenNoFollow,
            style: theme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ValueListenableBuilder(
          valueListenable: controller.progress,
          builder: (context, progress, _) => _SeekBar(
            progress,
            onSeek: (to) => run(() => controller.seek(to)),
          ),
        ),
        const SizedBox(height: AppSpacing.unit),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            IconButton(
              tooltip: l10n.listenPreviousSurah,
              icon: const Icon(AppIcons.previousTrack),
              onPressed: now.reading.before(now.surah.number) == null
                  ? null
                  : () => run(controller.previousSurah),
            ),
            IconButton(
              tooltip: l10n.listenPreviousVerse,
              icon: const Icon(AppIcons.previous),
              onPressed: now.followed
                  ? () => run(controller.previousVerse)
                  : null,
            ),
            IconButton.filled(
              iconSize: AppIconSize.feature,
              tooltip: now.playing ? l10n.listenPause : l10n.listenPlay,
              icon: Icon(now.playing ? AppIcons.pause : AppIcons.play),
              onPressed: now.phase == RecitationPhase.loading
                  ? null
                  : () => run(controller.toggle),
            ),
            IconButton(
              tooltip: l10n.listenNextVerse,
              icon: const Icon(AppIcons.next),
              onPressed: now.followed ? () => run(controller.nextVerse) : null,
            ),
            IconButton(
              tooltip: l10n.listenNextSurah,
              icon: const Icon(AppIcons.nextTrack),
              onPressed: now.reading.after(now.surah.number) == null
                  ? null
                  : () => run(controller.nextSurah),
            ),
          ],
        ),
        if (now.followed && now.verse != null)
          TextButton.icon(
            icon: const Icon(AppIcons.quran, size: AppIconSize.inline),
            label: Text(l10n.listenGoToVerse, textAlign: TextAlign.center),
            onPressed: () {
              final router = GoRouter.of(context);
              Navigator.pop(context);
              openRecitedVerse(router, now);
            },
          ),
        const SizedBox(height: AppSpacing.unit),
        ListGroup(
          children: [
            NavRow(
              leading: ReciterAvatar(
                reciter: now.reading.reciter,
                name: now.reading.name(language),
              ),
              title: now.reading.name(language),
              subtitle: now.reading.style(language),
              onTap: () => _openReciters(context),
            ),
            NavRow(
              icon: AppIcons.repeat,
              title: l10n.listenRepeat,
              onTap: () => run(
                () => showListenSheet<void>(
                  context,
                  RepeatPanel(now.surah, from: now.verse ?? 1),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.unit * 2),
        SectionHeader(l10n.listenSpeed),
        _SpeedStrip(
          selected: now.speed,
          onSelected: (speed) => run(() => controller.setSpeed(speed)),
        ),
        const SizedBox(height: AppSpacing.unit * 2),
        SectionHeader(l10n.listenSleep),
        Wrap(
          spacing: AppSpacing.unit,
          runSpacing: AppSpacing.unit / 2,
          children: [
            for (final choice in [null, ...sleepMinutes, sleepAtSurahEnd])
              ChoiceChip(
                label: Text(switch (choice) {
                  null => l10n.listenSleepOff,
                  sleepAtSurahEnd => l10n.listenSleepSurah,
                  _ => l10n.listenSleepMinutes(settings.number(choice)),
                }),
                selected: now.sleep == choice,
                onSelected: (_) => controller.setSleep(choice),
              ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.listenContinue),
          value: now.continueNext,
          onChanged: (on) => run(() => controller.setContinue(on)),
        ),
        Text(
          l10n.listenCredit,
          style: theme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

/// Where the sound is and how long it is; dragging goes there when it is let
/// go. It runs the way of the language, as every slider of the app. Nothing is
/// shown for what is not known yet: the line above says it in words.
class _SeekBar extends ConsumerStatefulWidget {
  const _SeekBar(this.progress, {required this.onSeek});

  final RecitationProgress progress;
  final ValueChanged<Duration> onSeek;

  @override
  ConsumerState<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends ConsumerState<_SeekBar> {
  /// In milliseconds, while a finger is on it.
  double? _dragged;

  @override
  Widget build(BuildContext context) {
    final (:at, :length) = widget.progress;
    if (at == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final style = Theme.of(context).textTheme.bodySmall
        ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    if (length == null) {
      return Text(
        clockText(settings, at),
        textAlign: TextAlign.center,
        style: style,
      );
    }
    final max = length.inMilliseconds.toDouble();
    final value = (_dragged ?? at.inMilliseconds.toDouble()).clamp(0.0, max);
    String text(double ms) =>
        clockText(settings, Duration(milliseconds: ms.round()));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Slider(
          value: value,
          max: max,
          semanticFormatterCallback: (ms) =>
              '${l10n.listenPosition} ${text(ms)}',
          onChanged: (ms) => setState(() => _dragged = ms),
          onChangeEnd: (ms) {
            setState(() => _dragged = null);
            widget.onSeek(Duration(milliseconds: ms.round()));
          },
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(text(value), style: style),
            Text(text(max), style: style),
          ],
        ),
      ],
    );
  }
}

/// The speeds as one small strip, always on one line.
class _SpeedStrip extends StatelessWidget {
  const _SpeedStrip({required this.selected, required this.onSelected});

  final double selected;
  final ValueChanged<double> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(AppRadius.small);
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      // The slow end is on the left in both languages, as on any player.
      child: Row(
        textDirection: TextDirection.ltr,
        children: [
          for (final speed in recitationSpeeds)
            Expanded(
              child: Semantics(
                container: true,
                button: true,
                selected: speed == selected,
                inMutuallyExclusiveGroup: true,
                child: InkWell(
                  onTap: () => onSelected(speed),
                  child: Container(
                    height: AppSpacing.minTouchTarget,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: speed == selected
                          ? colors.gold.withValues(alpha: 0.12)
                          : null,
                      // The edge tells the chosen one apart without color too.
                      border: Border.all(
                        color: speed == selected
                            ? colors.gold
                            : const Color(0x00000000),
                      ),
                      borderRadius: radius,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '$speed×',
                        textDirection: TextDirection.ltr,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: speed == selected
                              ? colors.gold
                              : colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The reading that a new start would use.
final _chosenReadingProvider = FutureProvider.autoDispose<Reading>((ref) async {
  final catalog = await ref.watch(recitationCatalogProvider.future);
  final now = ref.watch(recitationProvider.select((s) => s?.reading));
  if (now != null) return now;
  final prefs = await readRecitationPrefs(ref.watch(databaseProvider));
  return catalog.byId(prefs.reading) ?? catalog.fallback;
});

/// From verse to verse, how often each and how often all of it.
class RepeatPanel extends ConsumerStatefulWidget {
  const RepeatPanel(this.surah, {this.from = 1, this.to, super.key});

  final Surah surah;
  final int from;

  /// Five verses from [from] without it.
  final int? to;

  @override
  ConsumerState<RepeatPanel> createState() => _RepeatPanelState();
}

class _RepeatPanelState extends ConsumerState<RepeatPanel> {
  late int _from = widget.from.clamp(1, widget.surah.length);
  late int _to = (widget.to ?? _from + 4).clamp(_from, widget.surah.length);
  int _verseTimes = 3;
  int _rangeTimes = 1;

  /// The recitation goes straight on unless a silence is asked for.
  bool _pause = false;

  void _start() {
    unawaited(
      ref
          .read(recitationProvider.notifier)
          .start(
            surah: widget.surah.number,
            plan: RepeatPlan(
              from: _from,
              to: _to,
              verseTimes: _verseTimes,
              rangeTimes: _rangeTimes,
              pause: _pause,
            ),
          ),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    final reading = ref.watch(_chosenReadingProvider).value;
    final untimed = reading != null && !reading.timed;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            '${l10n.listenRepeat} · ${l10n.quranSurahName(surahTitle(settings, widget.surah.name, widget.surah.latinName))}',
            style: theme.titleMedium,
          ),
        ),
        const SizedBox(height: AppSpacing.unit),
        _Stepper(
          label: l10n.listenRepeatFrom,
          value: _from,
          max: widget.surah.length,
          onChanged: (v) => setState(() {
            _from = v;
            if (_to < v) _to = v;
          }),
        ),
        _Stepper(
          label: l10n.listenRepeatTo,
          value: _to,
          max: widget.surah.length,
          onChanged: (v) => setState(() {
            _to = v;
            if (_from > v) _from = v;
          }),
        ),
        _Stepper(
          label: l10n.listenRepeatVerse,
          value: _verseTimes,
          max: RepeatPlan.maxTimes,
          onChanged: (v) => setState(() => _verseTimes = v),
        ),
        _Stepper(
          label: l10n.listenRepeatRange,
          value: _rangeTimes,
          max: RepeatPlan.maxTimes,
          onChanged: (v) => setState(() => _rangeTimes = v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.listenRepeatPause),
          value: _pause,
          onChanged: (on) => setState(() => _pause = on),
        ),
        if (untimed) ...[
          ListenNote(
            l10n.listenRepeatUntimed,
            actions: [
              TextButton(
                onPressed: () => _openReciters(context),
                child: Text(l10n.listenReciters),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.unit),
        ],
        FilledButton(
          onPressed: untimed ? null : _start,
          child: Text(l10n.listenRepeatStart),
        ),
      ],
    );
  }
}

class _Stepper extends ConsumerWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final number = settings.number(value);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(label),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: '${l10n.listenLess}: $label',
              icon: const Icon(AppIcons.remove),
              onPressed: value > 1 ? () => onChanged(value - 1) : null,
            ),
            Semantics(
              label: '$label: $number',
              liveRegion: true,
              excludeSemantics: true,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 40),
                child: Text(number, textAlign: TextAlign.center),
              ),
            ),
            IconButton(
              tooltip: '${l10n.listenMore}: $label',
              icon: const Icon(AppIcons.add),
              onPressed: value < max ? () => onChanged(value + 1) : null,
            ),
          ],
        ),
      ],
    );
  }
}
