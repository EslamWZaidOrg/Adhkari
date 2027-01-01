/// The card of the home screen about the adhan and the spoken dhikr: a step
/// that is still missing, and an adhan that did not sound.
library;

import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/always/alive_channel.dart';
import 'package:adhkari/features/always/always_providers.dart';
import 'package:adhkari/features/always/always_screen.dart';
import 'package:adhkari/features/always/sound_setup.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class SoundsCard extends ConsumerStatefulWidget {
  const SoundsCard({super.key});

  @override
  ConsumerState<SoundsCard> createState() => _SoundsCardState();
}

class _SoundsCardState extends ConsumerState<SoundsCard> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => refreshSetup(ref));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(alwaysEnabledProvider)) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final waiting = ref.watch(soundsWaitingProvider);
    final settings = ref.watch(settingsProvider);
    final next = ref.watch(setupStatusProvider)?.missing.firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const LastAdhanCard(),
        if (waiting)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit * 2),
            child: AppCard(
              padding: EdgeInsetsDirectional.zero,
              child: NavRow(
                icon: AppIcons.mosque,
                title: settings.soundSetup != SoundSetup.on
                    ? l10n.alwaysCardStart
                    : l10n.alwaysCardMissing,
                subtitle: settings.soundSetup == SoundSetup.on && next != null
                    ? setupStepTitle(l10n, next)
                    : null,
                onTap: () => context.push(AppRoutes.always),
              ),
            ),
          ),
      ],
    );
  }
}

/// Why the last adhan was not heard, as far as the phone knows, with the
/// button that helps. Nothing when all is well.
class LastAdhanCard extends ConsumerWidget {
  const LastAdhanCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    if (settings.muted || !settings.prayerAlerts.adhanOn) {
      return const SizedBox.shrink();
    }
    final alive = ref.watch(aliveStateProvider).value;
    final last = alive?.adhan;
    final trouble = troubleOf(last?.result, last?.at, ref.watch(nowProvider));
    if (trouble == null) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final time = l10n.timeOf(last!.at, settings);
    final why = switch (trouble) {
      AdhanTrouble.off => l10n.alwaysMissOff,
      AdhanTrouble.stopped => l10n.alwaysMissStopped,
      AdhanTrouble.exact => l10n.alwaysMissExact,
      AdhanTrouble.battery => l10n.alwaysMissBattery,
      AdhanTrouble.notifications => l10n.alwaysMissNotifications,
      AdhanTrouble.blocked => l10n.alwaysMissBlocked,
      AdhanTrouble.failed => l10n.alwaysMissFailed,
      AdhanTrouble.unknown => l10n.alwaysMissUnknown,
    };
    Future<void> openSettings() =>
        ref.read(reminderServiceProvider).openSettings();
    final (String, Future<void> Function())? fix = switch (trouble) {
      AdhanTrouble.stopped => (
        l10n.alwaysOpenPage,
        () => doSetupStep(
          ref,
          brandOf(alive!.manufacturer) == null
              ? SetupStep.battery
              : SetupStep.autostart,
        ),
      ),
      AdhanTrouble.exact => (
        l10n.alwaysOpenPage,
        () => doSetupStep(ref, SetupStep.exact),
      ),
      AdhanTrouble.battery => (
        l10n.alwaysBatteryAction,
        () => doSetupStep(ref, SetupStep.battery),
      ),
      AdhanTrouble.notifications => (
        l10n.alwaysNotifyAction,
        () => doSetupStep(ref, SetupStep.notifications),
      ),
      AdhanTrouble.blocked => (l10n.alwaysOpenPage, openSettings),
      _ => null,
    };
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit * 2),
      child: AppCard(
        variant: AppCardVariant.outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.alwaysMissTitle(time),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(why),
            Wrap(
              alignment: WrapAlignment.end,
              children: [
                TextButton(
                  onPressed: () async {
                    await ref.read(aliveChannelProvider).dismiss();
                    ref.invalidate(aliveStateProvider);
                  },
                  child: Text(l10n.alwaysMissRead),
                ),
                if (fix != null)
                  TextButton(
                    onPressed: () => unawaited(fix.$2()),
                    child: Text(fix.$1),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Why the last spoken dhikr came without a voice, for the screen of it. Null
/// when it was said, or nothing is known.
String? voiceHeldBack(AppLocalizations l10n, String? result) =>
    switch (result) {
      'silentPhone' => l10n.alwaysHeldSilent,
      'volume' => l10n.alwaysHeldVolume,
      'media' => l10n.alwaysHeldMedia,
      'dnd' => l10n.alwaysHeldDnd,
      'blocked' => l10n.alwaysHeldBlocked,
      'busy' || 'call' => l10n.alwaysHeldBusy,
      'notifications' => l10n.alwaysMissNotifications,
      'noVoice' => l10n.voiceNoArabic,
      'failed' => l10n.alwaysHeldFailed,
      _ => null,
    };
