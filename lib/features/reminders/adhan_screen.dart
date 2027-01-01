import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/audio.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/host.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/features/reminders/adhan_plan.dart';
import 'package:adhkari/features/reminders/on_time.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The recording of [sound] among the files of the phone app.
AudioSource adhanSource(PrayerSound sound) => AudioSource.bundled(sound.file);

/// Stops an adhan that is playing here. Anything else, a recitation above all,
/// is not this screen's to stop.
Future<void> _stopAdhan(AudioPlayerBridge audio) async {
  final playing = audio.status.value.source;
  if (PrayerSound.recordings.map(adhanSource).contains(playing)) {
    await audio.stop();
  }
}

/// What is heard at the time of each prayer, and the recordings to listen to.
class AdhanScreen extends ConsumerStatefulWidget {
  const AdhanScreen({super.key});

  @override
  ConsumerState<AdhanScreen> createState() => _AdhanScreenState();
}

class _AdhanScreenState extends ConsumerState<AdhanScreen> {
  late final AudioPlayerBridge _audio = ref.read(audioProvider);
  late final AppLifecycleListener _lifecycle;

  /// The slider while it is dragged.
  double? _volume;

  @override
  void initState() {
    super.initState();
    _audio;
    // A preview does not play on behind another app.
    _lifecycle = AppLifecycleListener(
      onHide: () => unawaited(_stopAdhan(_audio)),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    // Not while the tree is being taken down.
    Future.microtask(() => _stopAdhan(_audio));
    super.dispose();
  }

  Future<void> _choose(PrayerTime prayer, PrayerSound sound) async {
    final controller = ref.read(settingsProvider.notifier);
    if (sound != PrayerSound.none) {
      final why = AppLocalizations.of(context).permissionWhyPrayer;
      if (!await ensureNotificationsAllowed(context, ref, why: why)) return;
      if (!mounted) return;
      if (ref.read(settingsProvider).prayer == null) {
        await context.push<void>(AppRoutes.cities);
        if (!mounted || ref.read(settingsProvider).prayer == null) return;
      }
    }
    await controller.change(
      (s) => s.copyWith(prayerAlerts: s.prayerAlerts.withSound(prayer, sound)),
    );
  }

  Future<void> _pick(PrayerTime prayer, PrayerSound current) async {
    final l10n = AppLocalizations.of(context);
    final picked = await showDialog<PrayerSound>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.prayerName(prayer)),
        children: [
          for (final sound in PrayerSound.values)
            ListTile(
              title: Text(soundName(l10n, sound)),
              selected: sound == current,
              trailing: sound == current ? const Icon(AppIcons.check) : null,
              onTap: () => Navigator.of(context).pop(sound),
            ),
        ],
      ),
    );
    if (picked != null && mounted) await _choose(prayer, picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final alerts = settings.prayerAlerts;
    final recorded = ref.watch(remoteSwitchProvider(RemoteFeature.adhan));
    final times = settings.prayer?.timesOn(ref.watch(nowProvider));
    final theme = Theme.of(context).textTheme;
    final note = theme.bodyMedium?.copyWith(
      color: context.colors.textSecondary,
    );
    final percent = _volume ?? alerts.volume.toDouble();
    const gap = SizedBox(height: AppSpacing.unit * 2);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.adhanTitle)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screenMargin,
          AppSpacing.unit,
          AppSpacing.screenMargin,
          AppSpacing.unit * 4,
        ),
        children: [
          Text(l10n.adhanIntro, style: note),
          if (!recorded.on) ...[
            gap,
            Text(
              [
                l10n.remoteAdhanOff,
                recorded.reason(l10n.localeName),
              ].where((line) => line.isNotEmpty).join('\n'),
              style: note,
            ),
          ],
          if (settings.muted) ...[
            gap,
            Semantics(
              liveRegion: true,
              child: Text(l10n.allMuted, style: note),
            ),
          ],
          gap,
          ListGroup(
            children: [
              if (times == null)
                NavRow(
                  icon: AppIcons.city,
                  title: l10n.chooseCity,
                  subtitle: l10n.prayerAlertsNeedCity,
                  onTap: () => context.push(AppRoutes.cities),
                ),
              for (final prayer in PrayerAlerts.allPrayers)
                ListTile(
                  contentPadding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  title: Text(
                    times == null
                        ? l10n.prayerName(prayer)
                        : '${l10n.prayerName(prayer)} · '
                              '${l10n.timeOf(times[prayer]!, settings)}',
                    style: theme.titleMedium,
                  ),
                  subtitle: Text(soundName(l10n, alerts.heardAt(prayer))),
                  trailing: const Icon(
                    AppIcons.expand,
                    size: AppIconSize.inline,
                  ),
                  onTap: () => _pick(prayer, alerts.heardAt(prayer)),
                ),
            ],
          ),
          const OnTimeCard(),
          gap,
          SectionHeader(l10n.adhanListenHeader),
          const SizedBox(height: AppSpacing.unit),
          ValueListenableBuilder<AudioStatus>(
            valueListenable: _audio.status,
            builder: (context, status, _) => ListGroup(
              children: [
                for (final sound in PrayerSound.recordings)
                  _Preview(
                    name: recordingName(l10n, sound),
                    playing: status.isPlaying(adhanSource(sound)),
                    onPressed: (playing) => unawaited(
                      playing
                          ? _audio.stop()
                          : _audio.play(
                              adhanSource(sound),
                              volume: isIOS
                                  ? 1
                                  : percent / PrayerAlerts.maxVolume,
                            ),
                    ),
                  ),
              ],
            ),
          ),
          if (!isIOS) ...[
            gap,
            Text(l10n.adhanVolume, style: theme.titleMedium),
            Slider(
              value: percent,
              min: PrayerAlerts.minVolume.toDouble(),
              max: PrayerAlerts.maxVolume.toDouble(),
              divisions: 8,
              label: settings.number(percent.round()),
              semanticFormatterCallback: (value) =>
                  '${l10n.adhanVolume} ${settings.number(value.round())}%',
              onChanged: (value) => setState(() => _volume = value),
              onChangeEnd: (value) async {
                await ref
                    .read(settingsProvider.notifier)
                    .change(
                      (s) => s.copyWith(
                        prayerAlerts: s.prayerAlerts.copyWith(
                          volume: value.round(),
                        ),
                      ),
                    );
                if (mounted) setState(() => _volume = null);
              },
            ),
          ],
          gap,
          Text(l10n.adhanFajrNote, style: note),
          const SizedBox(height: AppSpacing.unit),
          Text(isIOS ? l10n.adhanNoteIos : l10n.adhanNoteAndroid, style: note),
        ],
      ),
    );
  }
}

/// One recording with its button to play and stop.
class _Preview extends StatelessWidget {
  const _Preview({
    required this.name,
    required this.playing,
    required this.onPressed,
  });

  final String name;
  final bool playing;
  final ValueChanged<bool> onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListTile(
      contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 4, 8, 4),
      title: Text(name),
      trailing: IconButton(
        icon: Icon(
          playing ? AppIcons.stop : AppIcons.play,
          color: context.colors.gold,
        ),
        tooltip: playing
            ? l10n.adhanStopListening(name)
            : l10n.adhanListen(name),
        onPressed: () => onPressed(playing),
      ),
    );
  }
}

/// The whole adhan after its notification was tapped on an iPhone, with the
/// way to stop it. Closes by itself at the end.
class AdhanPlayingDialog extends ConsumerStatefulWidget {
  const AdhanPlayingDialog(this.sound, {super.key});

  final PrayerSound sound;

  @override
  ConsumerState<AdhanPlayingDialog> createState() => _AdhanPlayingDialogState();
}

class _AdhanPlayingDialogState extends ConsumerState<AdhanPlayingDialog> {
  late final AudioPlayerBridge _audio = ref.read(audioProvider);

  @override
  void initState() {
    super.initState();
    unawaited(_audio.play(adhanSource(widget.sound)));
    _audio.status.addListener(_onStatus);
  }

  void _onStatus() {
    final state = _audio.status.value.state;
    if (state != AudioState.completed && state != AudioState.failed) return;
    _audio.status.removeListener(_onStatus);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _audio.status.removeListener(_onStatus);
    Future.microtask(() => _stopAdhan(_audio));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.adhanPlaying),
      content: Text(recordingName(l10n, widget.sound)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.adhanStop),
        ),
      ],
    );
  }
}
