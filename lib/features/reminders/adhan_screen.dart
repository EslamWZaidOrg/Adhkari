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
import 'package:adhkari/features/always/sounds_card.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/features/reminders/adhan_plan.dart';
import 'package:adhkari/features/reminders/on_time.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/features/reminders/voice/voice_screen.dart';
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
  static const _phoneChannel = AdhanChannel();
  late final AudioPlayerBridge _audio = ref.read(audioProvider);
  late final AppLifecycleListener _lifecycle;

  /// The slider while it is dragged.
  double? _volume;

  /// What an Android phone plays now as a preview.
  PrayerSound? _previewing;

  AdhanPhone? _phone;

  @override
  void initState() {
    super.initState();
    _audio;
    _lifecycle = AppLifecycleListener(
      // A preview does not play on behind another app.
      onHide: () => unawaited(_stopPreview()),
      // Something may have been allowed in the settings of the system.
      onResume: () {
        ref.invalidate(notificationsAllowedProvider);
        ref.invalidate(exactAlarmsAllowedProvider);
        unawaited(_check());
      },
    );
    if (!isIOS) {
      _phoneChannel.onPreviewDone(() {
        if (mounted) setState(() => _previewing = null);
      });
      unawaited(_check());
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    if (!isIOS) {
      _phoneChannel.onPreviewDone(null);
      if (_previewing != null) unawaited(_phoneChannel.stopPreview());
    }
    // Not while the tree is being taken down.
    Future.microtask(() => _stopAdhan(_audio));
    super.dispose();
  }

  Future<void> _check() async {
    if (isIOS) return;
    final phone = await _phoneChannel.phone();
    if (mounted) setState(() => _phone = phone);
  }

  Future<void> _stopPreview() async {
    if (isIOS) return _stopAdhan(_audio);
    if (_previewing == null) return;
    setState(() => _previewing = null);
    await _phoneChannel.stopPreview();
  }

  Future<void> _preview(PrayerSound sound, PrayerAlerts alerts) async {
    await _phoneChannel.stopPreview();
    final started = await _phoneChannel.preview(
      sound,
      volume: (_volume ?? alerts.volume) / PrayerAlerts.maxVolume,
      alarm: alerts.overSilent,
    );
    if (mounted) setState(() => _previewing = started ? sound : null);
    await _check();
  }

  Future<void> _change(PrayerAlerts Function(PrayerAlerts) change) => ref
      .read(settingsProvider.notifier)
      .change((s) => s.copyWith(prayerAlerts: change(s.prayerAlerts)));

  /// What a sound needs: notifications, then a city.
  Future<bool> _ready() async {
    final why = AppLocalizations.of(context).permissionWhyPrayer;
    if (!await ensureNotificationsAllowed(context, ref, why: why)) return false;
    if (!mounted) return false;
    if (ref.read(settingsProvider).prayer == null) {
      await context.push<void>(AppRoutes.cities);
      if (!mounted || ref.read(settingsProvider).prayer == null) return false;
    }
    return true;
  }

  /// The one switch: everything the adhan needs, then all five prayers.
  Future<void> _turn(bool on) async {
    if (!on) return _change((alerts) => alerts.withAdhan(false));
    if (!await _ready() || !mounted) return;
    await ref
        .read(settingsProvider.notifier)
        .change(
          (s) => s.copyWith(
            muted: false,
            prayerAlerts: s.prayerAlerts.withAdhan(true),
          ),
        );
    if (mounted && !isIOS) await askExactAlarms(context, ref);
  }

  Future<void> _test() async {
    await _stopPreview();
    if (!mounted || !await _ready() || !mounted) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (!await ref.read(reminderServiceProvider).isExactAllowed()) {
      if (!mounted) return;
      await allowExactAlarms(ref);
      if (!mounted) return;
    }
    final set = await _phoneChannel.test(
      adhanTestItem(ref.read(settingsProvider), l10n),
    );
    messenger.showSnackBar(
      SnackBar(content: Text(set ? l10n.adhanTestSoon : l10n.adhanNoExact)),
    );
  }

  Future<void> _choose(PrayerTime prayer, PrayerSound sound) async {
    if (sound != PrayerSound.none && (!await _ready() || !mounted)) return;
    await _change((alerts) => alerts.withSound(prayer, sound));
    if (sound == PrayerSound.voice && mounted && !isIOS) {
      await askExactAlarms(context, ref);
    }
  }

  /// The alert before [prayer]: the short tone, or its words said aloud.
  Future<void> _chooseEarly(PrayerTime prayer, bool spoken) async {
    if (spoken && (!await _ready() || !mounted)) return;
    await _change(
      (alerts) => alerts.copyWith(
        spokenEarly: spoken
            ? {...alerts.spokenEarly, prayer}
            : alerts.spokenEarly.difference({prayer}),
      ),
    );
    if (spoken && mounted && !isIOS) await askExactAlarms(context, ref);
  }

  Future<void> _pick(PrayerTime prayer, PrayerSound current) async {
    final l10n = AppLocalizations.of(context);
    final alerts = ref.read(settingsProvider).prayerAlerts;
    final early = alerts.spokenEarly.contains(prayer);
    // A sound for the time, or the choice for the alert before it.
    final picked = await showDialog<(PrayerSound?, bool?)>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.prayerName(prayer)),
        children: [
          for (final sound in PrayerSound.values)
            ListTile(
              title: Text(soundName(l10n, sound)),
              selected: sound == current,
              trailing: sound == current ? const Icon(AppIcons.check) : null,
              onTap: () => Navigator.of(context).pop((sound, null)),
            ),
          if (alerts.earlyOn && alerts.prayers.contains(prayer))
            SwitchListTile(
              title: Text(l10n.voiceEarlySpoken),
              subtitle: Text(l10n.voiceEarlyTitle),
              value: early,
              onChanged: (value) => Navigator.of(context).pop((null, value)),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    final (sound, spoken) = picked;
    if (sound != null) await _choose(prayer, sound);
    if (spoken != null) await _chooseEarly(prayer, spoken);
  }

  /// The next prayer with the full adhan, and its time.
  (PrayerTime, DateTime)? _next(AppSettings settings, DateTime now) {
    for (var day = 0; day < 2; day++) {
      final times = settings.prayer!.timesOn(
        DateTime(now.year, now.month, now.day + day),
      );
      for (final prayer in PrayerAlerts.allPrayers) {
        final at = times[prayer]!;
        if (at.isAfter(now) && settings.prayerAlerts.heardAt(prayer).isAdhan) {
          return (prayer, at);
        }
      }
    }
    return null;
  }

  /// Only what really keeps the adhan from sounding, each with the button that puts it right.
  List<({String text, String action, Future<void> Function() fix})> _missing(
    AppLocalizations l10n,
    AppSettings settings,
  ) {
    final service = ref.read(reminderServiceProvider);
    final allowed = ref.watch(notificationsAllowedProvider).value ?? true;
    final exact = ref.watch(exactAlarmsAllowedProvider).value ?? true;
    final alerts = settings.prayerAlerts;
    final phone = _phone;
    return [
      if (settings.prayer == null)
        (
          text: l10n.adhanNoCity,
          action: l10n.chooseCity,
          fix: () async {
            await context.push<void>(AppRoutes.cities);
          },
        ),
      if (!allowed)
        (
          text: l10n.adhanNoNotifications,
          action: l10n.allow,
          fix: () async {
            if (!await service.requestPermission()) {
              await service.openSettings();
            }
            ref.invalidate(notificationsAllowedProvider);
          },
        ),
      if (settings.muted)
        (
          text: l10n.allMuted,
          action: l10n.adhanUnmute,
          fix: () => ref
              .read(settingsProvider.notifier)
              .change((s) => s.copyWith(muted: false)),
        ),
      if (!isIOS && !exact)
        (
          text: l10n.adhanNoExact,
          action: l10n.adhanFixExact,
          fix: () => allowExactAlarms(ref),
        ),
      if (phone != null && alerts.overSilent && phone.alarmVolume == 0)
        (
          text: l10n.adhanVolumeZero,
          action: l10n.adhanRaiseVolume,
          fix: _phoneChannel.raiseVolume,
        ),
      if (phone != null && !alerts.overSilent && phone.silent)
        (
          text: l10n.adhanSilentNow,
          action: l10n.adhanLetOverSilent,
          fix: () => _change((a) => a.copyWith(overSilent: true)),
        ),
      if (phone != null && phone.blocked)
        (
          text: l10n.adhanBlocked,
          action: l10n.openSettings,
          fix: service.openSettings,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final alerts = settings.prayerAlerts;
    final recorded = ref.watch(remoteSwitchProvider(RemoteFeature.adhan));
    final now = ref.watch(nowProvider);
    final times = settings.prayer?.timesOn(now);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final note = theme.bodyMedium?.copyWith(color: colors.textSecondary);
    final percent = _volume ?? alerts.volume.toDouble();
    final on = alerts.adhanOn && settings.prayer != null;
    final missing = alerts.adhanOn
        ? _missing(l10n, settings)
        : const <({String text, String action, Future<void> Function() fix})>[];
    final next = on && recorded.on && missing.isEmpty
        ? _next(settings, now)
        : null;
    const gap = SizedBox(height: AppSpacing.unit * 2);
    const tilePadding = EdgeInsetsDirectional.fromSTEB(16, 4, 12, 4);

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
          const LastAdhanCard(),
          if (!recorded.on) ...[
            Text(
              [
                l10n.remoteAdhanOff,
                recorded.reason(l10n.localeName),
              ].where((line) => line.isNotEmpty).join('\n'),
              style: note,
            ),
            gap,
          ],
          ListGroup(
            children: [
              SwitchListTile(
                contentPadding: tilePadding,
                title: Text(l10n.adhanSwitch, style: theme.titleMedium),
                subtitle: Text(l10n.adhanSwitchNote),
                value: on,
                onChanged: (value) => unawaited(_turn(value)),
              ),
              if (!isIOS)
                SwitchListTile(
                  contentPadding: tilePadding,
                  title: Text(l10n.adhanOverSilent),
                  value: alerts.overSilent,
                  // A silent phone matters only with this off.
                  onChanged: (value) async {
                    await _change((a) => a.copyWith(overSilent: value));
                    if (mounted) await _check();
                  },
                ),
            ],
          ),
          if (alerts.adhanOn) ...[
            gap,
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (missing.isEmpty)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          AppIcons.checkCircle,
                          color: colors.gold,
                          size: AppIconSize.inline,
                        ),
                        const SizedBox(width: AppSpacing.unit),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.adhanStatusOk,
                                style: theme.titleMedium,
                              ),
                              if (next != null)
                                Text(
                                  l10n.adhanNext(
                                    l10n.prayerName(next.$1),
                                    l10n.timeOf(next.$2, settings),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  for (final (i, item) in missing.indexed) ...[
                    if (i > 0) const Divider(height: AppSpacing.unit * 3),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          AppIcons.warning,
                          color: colors.gold,
                          size: AppIconSize.inline,
                        ),
                        const SizedBox(width: AppSpacing.unit),
                        Expanded(child: Text(item.text)),
                      ],
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: () async {
                          await item.fix();
                          if (mounted) await _check();
                        },
                        child: Text(item.action),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (!isIOS) ...[
            gap,
            FilledButton.icon(
              onPressed: () => unawaited(_test()),
              icon: const Icon(AppIcons.bellActive, size: AppIconSize.inline),
              label: Text(l10n.adhanTest, textAlign: TextAlign.center),
            ),
          ],
          gap,
          SectionHeader(l10n.adhanPerPrayer),
          const SizedBox(height: AppSpacing.unit),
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
                  contentPadding: tilePadding,
                  title: Text(
                    times == null
                        ? l10n.prayerName(prayer)
                        : '${l10n.prayerName(prayer)} · '
                              '${l10n.timeOf(times[prayer]!, settings)}',
                    style: theme.titleMedium,
                  ),
                  subtitle: Text(
                    [
                      soundName(l10n, alerts.heardAt(prayer)),
                      if (alerts.earlyOn &&
                          alerts.prayers.contains(prayer) &&
                          alerts.spokenEarly.contains(prayer))
                        l10n.voiceEarlySpoken,
                    ].join(' · '),
                  ),
                  trailing: const Icon(
                    AppIcons.expand,
                    size: AppIconSize.inline,
                  ),
                  onTap: () => _pick(prayer, alerts.heardAt(prayer)),
                ),
            ],
          ),
          if (PrayerAlerts.allPrayers.any(
            (p) =>
                alerts.heardAt(p) == PrayerSound.voice ||
                alerts.spokenEarly.contains(p),
          ))
            const VoiceStatus(),
          // Battery saving and the habits of some makers: advice, not a fault.
          if (!isIOS) ...[
            gap,
            ListGroup(
              children: [
                NavRow(
                  title: l10n.adhanTrouble,
                  onTap: () => context.push(AppRoutes.reminderHelp),
                ),
              ],
            ),
          ],
          if (!on) const OnTimeCard(),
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
                    playing: isIOS
                        ? status.isPlaying(adhanSource(sound))
                        : _previewing == sound,
                    onPressed: (playing) => unawaited(
                      playing
                          ? (isIOS ? _audio.stop() : _stopPreview())
                          : (isIOS
                                ? _audio.play(adhanSource(sound), volume: 1)
                                : _preview(sound, alerts)),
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
                await _change((a) => a.copyWith(volume: value.round()));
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
