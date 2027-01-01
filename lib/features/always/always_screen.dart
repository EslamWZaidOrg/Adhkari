import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/host.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/always/alive_channel.dart';
import 'package:adhkari/features/always/always_providers.dart';
import 'package:adhkari/features/always/sound_setup.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/reminders/on_time.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/features/reminders/voice/voice_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

String setupStepTitle(AppLocalizations l10n, SetupStep step) => switch (step) {
  SetupStep.city => l10n.alwaysCity,
  SetupStep.notifications => l10n.alwaysNotify,
  SetupStep.exact => l10n.alwaysExact,
  SetupStep.battery => l10n.alwaysBattery,
  SetupStep.autostart => l10n.alwaysAutostart,
};

String _why(AppLocalizations l10n, SetupStep step, PhoneBrand? brand) =>
    switch (step) {
      SetupStep.city => l10n.alwaysCityWhy,
      SetupStep.notifications => l10n.alwaysNotifyWhy,
      SetupStep.exact => l10n.alwaysExactWhy,
      SetupStep.battery => l10n.alwaysBatteryWhy,
      SetupStep.autostart => switch (brand) {
        PhoneBrand.xiaomi => l10n.notifXiaomi,
        PhoneBrand.oppo => l10n.notifOppo,
        PhoneBrand.vivo => l10n.alwaysVivo,
        PhoneBrand.huawei => l10n.notifHuawei,
        PhoneBrand.samsung || null => l10n.notifSamsung,
      },
    };

String _action(AppLocalizations l10n, SetupStep step) => switch (step) {
  SetupStep.city => l10n.chooseCity,
  SetupStep.notifications => l10n.alwaysNotifyAction,
  SetupStep.exact => l10n.alwaysOpenPage,
  SetupStep.battery => l10n.alwaysBatteryAction,
  SetupStep.autostart => l10n.alwaysOpenPage,
};

IconData _icon(SetupStep step) => switch (step) {
  SetupStep.city => AppIcons.city,
  SetupStep.notifications => AppIcons.bell,
  SetupStep.exact => AppIcons.clock,
  SetupStep.battery => AppIcons.tune,
  SetupStep.autostart => AppIcons.refresh,
};

/// Opens what [step] needs. The step ticks itself when it is done.
Future<void> doSetupStep(WidgetRef ref, SetupStep step) async {
  switch (step) {
    case SetupStep.city:
      await ref.read(routerProvider).push<void>(AppRoutes.cities);
    case SetupStep.notifications:
      final service = ref.read(reminderServiceProvider);
      if (!await service.requestPermission()) await service.openSettings();
    case SetupStep.exact:
      await allowExactAlarms(ref);
    case SetupStep.battery:
      await ref.read(platformProvider).openBatterySettings();
    case SetupStep.autostart:
      final settings = ref.read(settingsProvider.notifier);
      await ref.read(aliveChannelProvider).openAutostart();
      await settings.change((s) => s.copyWith(autostartSeen: true));
  }
}

/// Keeps the adhan and the spoken dhikr on: two switches, then one step at a
/// time with one button.
class AlwaysScreen extends ConsumerStatefulWidget {
  const AlwaysScreen({super.key});

  @override
  ConsumerState<AlwaysScreen> createState() => _AlwaysScreenState();
}

class _AlwaysScreenState extends ConsumerState<AlwaysScreen> {
  late final AppLifecycleListener _lifecycle;

  /// The switches as long as nothing is turned on: for who updated.
  late bool _adhan = offersAdhan(ref.read(settingsProvider));
  bool _voice = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => refreshSetup(ref));
    // Shown once by itself. Left without an answer it waits on the home screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final settings = ref.read(settingsProvider);
      if (settings.soundSetup != SoundSetup.ask) return;
      unawaited(
        ref
            .read(settingsProvider.notifier)
            .change((s) => s.copyWith(soundSetup: SoundSetup.waiting)),
      );
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _save({required bool adhan, required bool voice}) => ref
      .read(settingsProvider.notifier)
      .change((s) => withSounds(s, adhan: adhan, voice: voice));

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) {
        refreshSetup(ref);
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final settings = ref.watch(settingsProvider);
    final status = ref.watch(setupStatusProvider);
    final applied = settings.soundSetup == SoundSetup.on;
    final adhan = applied ? settings.prayerAlerts.adhanOn : _adhan;
    final voice = applied ? settings.voice.enabled : _voice;
    final noVoice = voice && ref.watch(voiceArabicProvider).value == false;
    final next = applied ? status?.missing.firstOrNull : null;

    void turn({bool? adhanOn, bool? voiceOn}) {
      final a = adhanOn ?? adhan;
      final v = voiceOn ?? voice;
      if (applied) {
        unawaited(_save(adhan: a, voice: v));
      } else {
        setState(() {
          _adhan = a;
          _voice = v;
        });
      }
    }

    final buttons = <Widget>[
      FilledButton(
        onPressed: _busy || applied && status == null
            ? null
            : !applied
            ? () => unawaited(_run(() => _save(adhan: adhan, voice: voice)))
            : next != null
            ? () => unawaited(_run(() => doSetupStep(ref, next)))
            : () => context.pop(),
        child: Text(
          !applied
              ? l10n.alwaysStart
              : next != null
              ? _action(l10n, next)
              : l10n.alwaysDone,
          textAlign: TextAlign.center,
        ),
      ),
      if (!applied || next != null) ...[
        const SizedBox(height: 4),
        TextButton(
          onPressed: _busy ? null : () => context.pop(),
          child: Text(l10n.alwaysLater),
        ),
      ],
    ];
    final large = hasLargeText(context);
    const tilePadding = EdgeInsetsDirectional.symmetric(horizontal: 16);

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSpacing.screenMargin,
                ),
                children: [
                  Semantics(
                    header: true,
                    child: Text(l10n.alwaysTitle, style: theme.headlineSmall),
                  ),
                  const SizedBox(height: AppSpacing.unit * 2),
                  ListGroup(
                    children: [
                      SwitchListTile(
                        contentPadding: tilePadding,
                        title: Text(l10n.alwaysAdhan, style: theme.titleMedium),
                        subtitle: Text(
                          isIOS
                              ? l10n.alwaysAdhanNoteIos
                              : l10n.alwaysAdhanNote,
                        ),
                        value: adhan,
                        onChanged: (on) => turn(adhanOn: on),
                      ),
                      SwitchListTile(
                        contentPadding: tilePadding,
                        title: Text(l10n.alwaysVoice, style: theme.titleMedium),
                        subtitle: Text(l10n.alwaysVoiceNote),
                        value: voice,
                        onChanged: (on) => turn(voiceOn: on),
                      ),
                    ],
                  ),
                  if (noVoice) const VoiceStatus(),
                  if (applied && status != null && status.steps.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.unit * 2),
                    ListGroup(
                      children: [
                        for (final step in status.steps)
                          _StepRow(
                            icon: _icon(step),
                            title: setupStepTitle(l10n, step),
                            done: !status.missing.contains(step),
                            why: step == next
                                ? _why(l10n, step, status.brand)
                                : null,
                          ),
                      ],
                    ),
                  ],
                  if (!applied) ...[
                    const SizedBox(height: AppSpacing.unit * 2),
                    Text(
                      l10n.alwaysBody,
                      style: theme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.unit * 2),
                  // With large text they scroll with the rest.
                  if (large) ...buttons,
                ],
              ),
            ),
            if (!large)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  AppSpacing.screenMargin,
                  AppSpacing.unit,
                  AppSpacing.screenMargin,
                  12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: buttons,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.icon,
    required this.title,
    required this.done,
    required this.why,
  });

  final IconData icon;
  final String title;
  final bool done;

  /// Said only for the step that is asked for now.
  final String? why;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    return MergeSemantics(
      child: ListTile(
        leading: Icon(
          done ? AppIcons.checkCircle : icon,
          color: done || why != null ? colors.gold : colors.textMuted,
          semanticLabel: done ? l10n.alwaysStepDone : null,
        ),
        title: Text(title, style: Theme.of(context).textTheme.titleMedium),
        subtitle: why == null ? null : Text(why!),
      ),
    );
  }
}
