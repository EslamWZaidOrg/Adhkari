import 'dart:async';

import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/reminders/link_opener.dart';
import 'package:adhkari/features/reminders/reminder_choices.dart';
import 'package:adhkari/features/reminders/reminder_editor.dart';
import 'package:adhkari/features/reminders/reminder_rules.dart';
import 'package:adhkari/features/reminders/reminder_service.dart';
import 'package:adhkari/features/share_today/share_pick.dart';
import 'package:adhkari/features/suggestions/welcome_presenter.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// False in widget tests that are about something else.
final reminderAskEnabledProvider = Provider<bool>((ref) => true);

final reminderAskProvider = Provider<ReminderAsk>(ReminderAsk.new);

/// Asks for reminders: turns on what was chosen, and offers them once to who
/// was never asked.
class ReminderAsk {
  ReminderAsk(this._ref);

  final Ref _ref;
  Route<ReminderChoice>? _route;
  bool _busy = false;

  /// Turns on [choice] and turns off the rest of what it covers. The system
  /// dialog for the permission comes first. The choice is kept when the answer
  /// is no, so that it works as soon as notifications are allowed.
  Future<void> turnOn(ReminderChoice choice) async {
    final settings = _ref.read(settingsProvider.notifier);
    final content = _ref.read(contentProvider);
    final granted = await _ref
        .read(reminderServiceProvider)
        .requestPermission();
    // The weekly pictures are never turned on while notifications are blocked.
    final pictures =
        choice.pictures && granted && dailySharePool(content).isNotEmpty;
    _ref.invalidate(notificationsAllowedProvider);
    await settings.change(
      (s) => s.copyWith(
        reminders: {
          for (final MapEntry(key: kind, value: reminder)
              in s.reminders.entries)
            kind: content.has(kind)
                ? reminder.copyWith(enabled: choice.wirds.contains(kind))
                : reminder,
        },
        nudges: s.nudges.copyWith(enabled: choice.dhikr),
        pictures: s.pictures
            .withSlot(ShareSlot.thursday, on: pictures)
            .withSlot(ShareSlot.friday, on: pictures),
        nudgeOfferDone: true,
        // Without a city they are turned on only once one is chosen.
        prayerAlerts: s.prayerAlerts.copyWith(
          enabled: choice.prayer && s.prayer != null,
        ),
        remindersAsked: true,
      ),
    );
    if (choice.prayer && _ref.read(settingsProvider).prayer == null) {
      await turnOnPrayerAlerts();
    }
  }

  /// Turns the prayer notifications on, for [only] one prayer if given. Without
  /// a city the list of cities opens first, and leaving it without a choice
  /// changes nothing.
  Future<void> turnOnPrayerAlerts({PrayerTime? only}) async {
    if (_ref.read(settingsProvider).prayer == null) {
      await _ref.read(routerProvider).push<void>(AppRoutes.cities);
      if (_ref.read(settingsProvider).prayer == null) return;
    }
    await _ref
        .read(settingsProvider.notifier)
        .change(
          (s) => s.copyWith(
            prayerAlerts: only == null
                ? s.prayerAlerts.copyWith(enabled: true)
                : s.prayerAlerts.withPrayer(only, true),
          ),
        );
  }

  /// Shows the sheet if it is due and the home screen is what the user sees.
  /// True when it was put up.
  Future<bool> maybeShow() async {
    if (!_ref.read(reminderAskEnabledProvider) || _busy) return false;
    _busy = true;
    try {
      return await _maybeShow();
    } on PlatformException catch (e) {
      debugPrint('Cannot ask for reminders: $e');
      return false;
    } finally {
      _busy = false;
    }
  }

  Future<bool> _maybeShow() async {
    final opener = _ref.read(linkOpenerProvider);
    if (_route != null || opener.openedJustNow) return false;
    final before = _ref.read(settingsProvider);
    if (!before.onboarded || before.remindersAsked || before.muted) {
      return false;
    }
    final allowed = await _ref.read(reminderServiceProvider).isAllowed();
    final settings = _ref.read(settingsProvider);
    final content = _ref.read(contentProvider);
    Future<void> asked() => _ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(remindersAsked: true));
    if (!shouldOfferReminders(
      settings: settings,
      content: content,
      allowed: allowed,
    )) {
      // All is well: the sheet must not turn up on some later day.
      await asked();
      return false;
    }
    final navigator = _ref.read(navigatorKeysProvider).root.currentState;
    if (navigator == null || opener.openedJustNow || !homeIsOnTop(_ref)) {
      return false;
    }
    final context = navigator.context;
    if (!context.mounted) return false;
    final route = ModalBottomSheetRoute<ReminderChoice>(
      builder: (context) =>
          ReminderAskSheet(initial: ReminderChoice.of(settings, content)),
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      barrierLabel: AppLocalizations.of(context).close,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
    );
    _route = route;
    unawaited(
      navigator.push(route).then((choice) async {
        _route = null;
        if (choice != null) await turnOn(choice);
      }),
    );
    await asked();
    return true;
  }

  /// Takes the sheet away, for example when a notification is tapped.
  void dismiss() {
    final route = _route;
    _route = null;
    if (route != null && route.isActive) route.navigator?.removeRoute(route);
  }
}

/// The one offer, for who updated the app or skipped the introduction. Pops
/// with the choice, or with null for "not now".
class ReminderAskSheet extends StatefulWidget {
  const ReminderAskSheet({required this.initial, super.key});

  final ReminderChoice initial;

  @override
  State<ReminderAskSheet> createState() => _ReminderAskSheetState();
}

class _ReminderAskSheetState extends State<ReminderAskSheet> {
  late ReminderChoice _choice = widget.initial;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final top = <Widget>[
      Semantics(
        header: true,
        child: Text(l10n.introRemindersTitle, style: theme.headlineSmall),
      ),
      const SizedBox(height: AppSpacing.unit / 2),
      Text(
        l10n.askBody,
        style: theme.bodyMedium?.copyWith(color: context.colors.textSecondary),
      ),
      const SizedBox(height: AppSpacing.unit * 2),
      ReminderChoices(
        choice: _choice,
        onChanged: (choice) => setState(() => _choice = choice),
      ),
    ];
    final buttons = <Widget>[
      const SizedBox(height: 12),
      FilledButton(
        onPressed: _choice.isEmpty
            ? null
            : () => Navigator.of(context).pop(_choice),
        child: Text(l10n.askEnable, textAlign: TextAlign.center),
      ),
      const SizedBox(height: 4),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(l10n.notNow),
      ),
    ];
    const sides = AppSpacing.screenMargin;
    // With large text or on a short screen the buttons scroll with the rest,
    // otherwise they are always in view.
    final pinned =
        !hasLargeText(context) && MediaQuery.sizeOf(context).height >= 600;
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: sides),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [...top, if (!pinned) ...buttons],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(sides, 0, sides, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [if (pinned) ...buttons],
            ),
          ),
        ],
      ),
    );
  }
}
