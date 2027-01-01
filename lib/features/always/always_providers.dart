/// What the page of the adhan and the spoken dhikr and its card on the home
/// screen read, and when the page opens by itself.
library;

import 'dart:async';

import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/host.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/always/alive_channel.dart';
import 'package:adhkari/features/always/sound_setup.dart';
import 'package:adhkari/features/reminders/link_opener.dart';
import 'package:adhkari/features/reminders/on_time.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/suggestions/welcome_presenter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// False in widget tests that are about something else.
final alwaysEnabledProvider = Provider<bool>((ref) => true);

/// Whether Android leaves the app out of its battery saving; null when the
/// phone does not say.
final batteryFreeProvider = FutureProvider.autoDispose<bool?>((ref) async {
  if (isIOS) return null;
  try {
    return await ref.watch(platformProvider).ignoresBatteryLimits();
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
});

final aliveStateProvider = FutureProvider.autoDispose<AliveState?>(
  (ref) => ref.watch(aliveChannelProvider).state(),
);

typedef SetupStatus = ({
  PhoneBrand? brand,
  List<SetupStep> steps,
  List<SetupStep> missing,
});

/// Null until it is known whether notifications are allowed, so that nothing
/// is said and then taken back.
final setupStatusProvider = Provider.autoDispose<SetupStatus?>((ref) {
  final settings = ref.watch(settingsProvider);
  final allowed = ref.watch(notificationsAllowedProvider).value;
  final exact = ref.watch(exactAlarmsAllowedProvider).value;
  final battery = ref.watch(batteryFreeProvider).value;
  final alive = ref.watch(aliveStateProvider).value;
  if (allowed == null) return null;
  final brand = brandOf(alive?.manufacturer ?? '');
  final steps = setupSteps(
    adhan: settings.prayerAlerts.adhanOn,
    voice: settings.voice.enabled,
    ios: isIOS,
    brand: brand,
  );
  return (
    brand: brand,
    steps: steps,
    missing: missingSteps(
      steps,
      settings: settings,
      allowed: allowed,
      exact: exact,
      batteryFree: battery,
    ),
  );
});

/// Whether the home screen has the card of the adhan and the dhikr, which then
/// says by itself what is missing.
final soundsWaitingProvider = Provider.autoDispose<bool>((ref) {
  if (!ref.watch(alwaysEnabledProvider)) return false;
  final settings = ref.watch(settingsProvider);
  if (!settings.onboarded || settings.muted) return false;
  if (settings.soundSetup != SoundSetup.on) return true;
  return ref.watch(setupStatusProvider)?.missing.isNotEmpty ?? false;
});

/// Asks the phone again, after the user was in its settings.
void refreshSetup(WidgetRef ref) => ref
  ..invalidate(notificationsAllowedProvider)
  ..invalidate(exactAlarmsAllowedProvider)
  ..invalidate(batteryFreeProvider)
  ..invalidate(aliveStateProvider);

final soundSetupOpenerProvider = Provider<SoundSetupOpener>(
  SoundSetupOpener.new,
);

/// Shows the page once to who updated.
class SoundSetupOpener {
  SoundSetupOpener(this._ref);

  final Ref _ref;

  /// True when the page was opened.
  bool maybeOpen() {
    final settings = _ref.read(settingsProvider);
    if (!_ref.read(alwaysEnabledProvider) ||
        !settings.onboarded ||
        settings.muted ||
        settings.soundSetup != SoundSetup.ask ||
        _ref.read(linkOpenerProvider).openedJustNow ||
        !homeIsOnTop(_ref)) {
      return false;
    }
    unawaited(_ref.read(routerProvider).push<void>(AppRoutes.always));
    return true;
  }
}
