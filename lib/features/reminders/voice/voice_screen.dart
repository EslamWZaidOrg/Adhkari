import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/host.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/sync.dart';
import 'package:adhkari/core/voice_settings.dart';
import 'package:adhkari/features/always/always_providers.dart';
import 'package:adhkari/features/always/sounds_card.dart';
import 'package:adhkari/features/reminders/notification_plan.dart';
import 'package:adhkari/features/reminders/on_time.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/features/reminders/voice/voice_channel.dart';
import 'package:adhkari/features/reminders/voice/voice_plan.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Whether the phone has an Arabic voice; null when it cannot be told.
final voiceArabicProvider = FutureProvider.autoDispose<bool?>(
  (ref) => ref.watch(voiceChannelProvider).hasArabicVoice(),
);

/// Until when an iPhone holds the spoken dhikr, when that is not the whole of
/// what is planned ahead.
final voiceCoverProvider = FutureProvider.autoDispose<DateTime?>((ref) async {
  final settings = ref.watch(settingsProvider);
  if (!isIOS || !settings.voice.enabled) return null;
  final now = ref.watch(clockProvider)();
  final content = ref.watch(contentProvider);
  final facts = await loadReminderFacts(
    db: ref.watch(databaseProvider),
    settings: settings,
    content: content,
    now: now,
  );
  final plan = soonest(
    upcoming(
      planAll(now: now, settings: settings, content: content, facts: facts),
      now,
    ),
    iosPlanLimit,
  );
  final last = plan.where((item) => item.source is VoiceDue).lastOrNull?.at;
  if (last == null) return null;
  return last.isBefore(now.add(const Duration(days: extraDays - 1)))
      ? last
      : null;
});

String _pace(AppLocalizations l10n, AppSettings settings, int minutes) =>
    minutes < 60
    ? l10n.voiceMinutes(minutes, settings.number(minutes))
    : l10n.voiceHours(minutes ~/ 60, settings.number(minutes ~/ 60));

Future<void> _save(WidgetRef ref, VoiceSettings Function(VoiceSettings) edit) =>
    ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(voice: edit(s.voice)));

Future<void> _turn(BuildContext context, WidgetRef ref, bool on) async {
  final why = AppLocalizations.of(context).permissionWhyNudges;
  if (on && !await ensureNotificationsAllowed(context, ref, why: why)) return;
  await _save(ref, (v) => v.copyWith(enabled: on));
  if (on && !isIOS && context.mounted) await askExactAlarms(context, ref);
}

/// The switch and the way to its settings, in the notification center.
class VoiceEntry extends ConsumerWidget {
  const VoiceEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final voice = settings.voice;
    return ListGroup(
      children: [
        SwitchListTile(
          contentPadding: const EdgeInsetsDirectional.symmetric(
            horizontal: 16,
            vertical: 6,
          ),
          title: Text(
            l10n.voiceTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          subtitle: Text(
            voice.enabled
                ? l10n.voiceSummary(
                    _pace(l10n, settings, voice.every),
                    l10n.clockTime(voice.from, settings),
                    l10n.clockTime(voice.to, settings),
                  )
                : l10n.voiceNote,
          ),
          value: voice.enabled,
          onChanged: (on) => unawaited(_turn(context, ref, on)),
        ),
        NavRow(
          icon: AppIcons.tune,
          title: l10n.voiceSettings,
          onTap: () => context.push(AppRoutes.voiceDhikr),
        ),
      ],
    );
  }
}

/// Which voice is heard, or how to get one.
class VoiceStatus extends ConsumerStatefulWidget {
  const VoiceStatus({super.key});

  @override
  ConsumerState<VoiceStatus> createState() => _VoiceStatusState();
}

class _VoiceStatusState extends ConsumerState<VoiceStatus> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Back from the page where voices are added.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        ref.invalidate(voiceArabicProvider);
        unawaited(ref.read(syncProvider)());
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final arabic = ref.watch(voiceArabicProvider).value;
    final note = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: context.colors.textSecondary);
    if (arabic == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(arabic ? l10n.voiceSoundPhone : l10n.voiceNoArabic, style: note),
          if (!arabic && isIOS) Text(l10n.voiceInstallIos, style: note),
          if (!arabic && !isIOS)
            TextButton(
              onPressed: () =>
                  unawaited(ref.read(voiceChannelProvider).openVoiceInstall()),
              child: Text(l10n.voiceInstall),
            ),
        ],
      ),
    );
  }
}

/// The settings of the spoken dhikr.
class VoiceScreen extends ConsumerStatefulWidget {
  const VoiceScreen({super.key});

  @override
  ConsumerState<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends ConsumerState<VoiceScreen> {
  late final VoiceChannel _voice = ref.read(voiceChannelProvider);

  /// The phrase that is being heard.
  String? _playing;

  /// The slider while it is dragged.
  double? _volume;

  @override
  void initState() {
    super.initState();
    _voice.onPreviewDone(() {
      if (mounted) setState(() => _playing = null);
    });
  }

  @override
  void dispose() {
    _voice.onPreviewDone(null);
    if (_playing != null) unawaited(_voice.stopPreview());
    super.dispose();
  }

  Future<void> _listen(Dhikr dhikr, VoiceSettings voice) async {
    if (_playing == dhikr.id) {
      setState(() => _playing = null);
      return _voice.stopPreview();
    }
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final started = await _voice.preview((
      key: voiceKey(dhikr.id),
      text: dhikr.text,
    ), volume: voice.volume / VoiceSettings.maxVolume);
    if (!mounted) return;
    setState(() => _playing = started ? dhikr.id : null);
    if (!started) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.voiceNoArabic)));
    }
  }

  Future<void> _try() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final why = l10n.permissionWhyNudges;
    if (!await ensureNotificationsAllowed(context, ref, why: why)) return;
    if (!mounted) return;
    final answer = await ref
        .read(reminderServiceProvider)
        .tryVoice(ref.read(settingsProvider), ref.read(contentProvider), l10n);
    final message = switch (answer) {
      'quiet' => l10n.voiceTryQuiet,
      'noVoice' => l10n.voiceTryNoVoice,
      'blocked' => l10n.voiceTryBlocked,
      _ => null,
    };
    if (message != null) {
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _time({required bool from}) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final voice = ref.read(settingsProvider).voice;
    final picked = await pickMinute(context, from ? voice.from : voice.to);
    if (picked == null || !mounted) return;
    final next = from
        ? voice.copyWith(from: picked)
        : voice.copyWith(to: picked);
    if (next.from >= next.to) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.nudgesWindowInvalid)));
      return;
    }
    await _save(ref, (_) => next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final voice = settings.voice;
    final phrases = voicePhrases(ref.watch(contentProvider));
    final chosen = [
      for (final d in phrases)
        if (!voice.off.contains(d.id)) d,
    ];
    final exact = ref.watch(exactAlarmsAllowedProvider).value ?? true;
    final cover = ref.watch(voiceCoverProvider).value;
    final last = ref.watch(aliveStateProvider).value?.voice;
    final held = voiceHeldBack(l10n, last?.result);
    final theme = Theme.of(context).textTheme;
    final note = theme.bodyMedium?.copyWith(
      color: context.colors.textSecondary,
    );
    final percent = _volume ?? voice.volume.toDouble();
    const gap = SizedBox(height: AppSpacing.unit * 2);
    const tilePadding = EdgeInsetsDirectional.symmetric(horizontal: 16);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.voiceTitle)),
      body: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.screenMargin,
          AppSpacing.unit,
          AppSpacing.screenMargin,
          AppSpacing.unit * 4,
        ),
        children: [
          ListGroup(
            children: [
              SwitchListTile(
                contentPadding: tilePadding,
                title: Text(l10n.voiceTitle, style: theme.titleMedium),
                subtitle: Text(l10n.voiceNote),
                value: voice.enabled,
                onChanged: (on) => unawaited(_turn(context, ref, on)),
              ),
              SwitchListTile(
                contentPadding: tilePadding,
                title: Text(l10n.voiceSpeak),
                subtitle: Text(l10n.voiceSpeakNote),
                value: voice.speak,
                onChanged: (on) => _save(ref, (v) => v.copyWith(speak: on)),
              ),
            ],
          ),
          const VoiceStatus(),
          if (voice.enabled && voice.speak && held != null) ...[
            gap,
            Text(
              l10n.alwaysLastVoice(l10n.timeOf(last!.at, settings), held),
              style: note,
            ),
          ],
          if (voice.enabled && !isIOS && !exact) ...[
            gap,
            Text(l10n.voiceExactNote, style: note),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => allowExactAlarms(ref),
                child: Text(l10n.adhanFixExact),
              ),
            ),
          ],
          if (cover != null) ...[
            gap,
            Text(
              l10n.voiceCoverIos(
                '${MaterialLocalizations.of(context).formatShortMonthDay(cover)}'
                ' · ${l10n.timeOf(cover, settings)}',
              ),
              style: note,
            ),
          ],
          gap,
          FilledButton.icon(
            onPressed: chosen.isEmpty ? null : () => unawaited(_try()),
            icon: const Icon(AppIcons.bellActive, size: AppIconSize.inline),
            label: Text(l10n.voiceTry, textAlign: TextAlign.center),
          ),
          gap,
          SectionHeader(l10n.voiceEveryTitle),
          Wrap(
            spacing: AppSpacing.unit,
            children: [
              for (final minutes in VoiceSettings.everyChoices)
                ChoiceChip(
                  label: Text(_pace(l10n, settings, minutes)),
                  selected: minutes == voice.every,
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: (_) =>
                      _save(ref, (v) => v.copyWith(every: minutes)),
                ),
            ],
          ),
          gap,
          ListGroup(
            children: [
              NavRow(
                icon: AppIcons.clock,
                title: l10n.voiceFrom,
                subtitle: l10n.clockTime(voice.from, settings),
                onTap: () => unawaited(_time(from: true)),
              ),
              NavRow(
                icon: AppIcons.sleep,
                title: l10n.voiceTo,
                subtitle: l10n.clockTime(voice.to, settings),
                onTap: () => unawaited(_time(from: false)),
              ),
            ],
          ),
          gap,
          SectionHeader(l10n.voicePhrases),
          const SizedBox(height: AppSpacing.unit),
          ListGroup(
            children: [
              for (final dhikr in phrases)
                CheckboxListTile(
                  contentPadding: tilePadding,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    dhikr.text,
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.start,
                    style: theme.titleMedium?.copyWith(
                      fontFamily: AppFonts.dhikr,
                    ),
                  ),
                  secondary: IconButton(
                    icon: Icon(
                      _playing == dhikr.id ? AppIcons.stop : AppIcons.play,
                      color: context.colors.gold,
                    ),
                    tooltip: _playing == dhikr.id
                        ? l10n.voiceStop
                        : l10n.voiceListen(dhikr.text),
                    onPressed: () => unawaited(_listen(dhikr, voice)),
                  ),
                  value: !voice.off.contains(dhikr.id),
                  // At least one stays chosen.
                  onChanged: chosen.length == 1 && chosen.first.id == dhikr.id
                      ? null
                      : (on) => _save(
                          ref,
                          (v) => v.copyWith(
                            off: on!
                                ? v.off.difference({dhikr.id})
                                : {...v.off, dhikr.id},
                          ),
                        ),
                ),
            ],
          ),
          // An iPhone plays the sound as loud as its notifications.
          if (!isIOS) ...[
            gap,
            Text(l10n.voiceVolume, style: theme.titleMedium),
            Slider(
              value: percent,
              min: VoiceSettings.minVolume.toDouble(),
              max: VoiceSettings.maxVolume.toDouble(),
              divisions: 8,
              label: settings.number(percent.round()),
              semanticFormatterCallback: (value) =>
                  '${l10n.voiceVolume} ${settings.number(value.round())}%',
              onChanged: (value) => setState(() => _volume = value),
              onChangeEnd: (value) async {
                await _save(ref, (v) => v.copyWith(volume: value.round()));
                if (mounted) setState(() => _volume = null);
              },
            ),
          ],
          gap,
          Text(
            isIOS ? l10n.voiceRulesIos : l10n.voiceRulesAndroid,
            style: note,
          ),
        ],
      ),
    );
  }
}
