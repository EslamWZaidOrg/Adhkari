import 'dart:async';

import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/adhan_screen.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/reminder_ask.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/features/suggestions/welcome_presenter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What started the app, if it was a notification or the widget. Set by
/// main().
final launchTargetProvider = Provider<NotificationTarget?>((ref) => null);

final linkOpenerProvider = Provider<LinkOpener>(LinkOpener.new);

/// Opens the screen of a tapped notification or widget, with home behind it.
class LinkOpener {
  LinkOpener(this._ref);

  final Ref _ref;
  DateTime? _openedAt;

  /// A link has just opened the app, so no welcome card may cover it.
  bool get openedJustNow {
    final at = _openedAt;
    return at != null &&
        _ref.read(clockProvider)().difference(at) < const Duration(seconds: 10);
  }

  /// Takes away what may cover a screen that a link is about to open.
  void makeWay() {
    _openedAt = _ref.read(clockProvider)();
    _ref.read(welcomePresenterProvider).dismiss();
    _ref.read(reminderAskProvider).dismiss();
  }

  /// Does what a message of the owner offers.
  void openAction(RemoteAction action) {
    final router = _ref.read(routerProvider);
    final hasLibrary = _ref.read(libraryBaseProvider) != null;
    switch (action) {
      case OpenStore():
        final store = _ref.read(storeLinkProvider);
        if (store != null) {
          unawaited(_ref.read(platformProvider).openLink(store));
        }
      case OpenItem(:final id):
        if (hasLibrary) router.push(AppRoutes.onlineItem(id)).ignore();
      case OpenScreen(:final screen):
        switch (screen) {
          // The tabs are gone to, the other screens are opened over them.
          case RemoteScreen.home:
            router.go(AppRoutes.home);
          case RemoteScreen.adhkar:
            router.go(AppRoutes.library);
          case RemoteScreen.prayer:
            router.go(AppRoutes.prayerTab);
          case RemoteScreen.tasbih:
            router.go(AppRoutes.tasbih);
          case RemoteScreen.onlineLibrary:
            if (hasLibrary) router.push(AppRoutes.onlineLibrary).ignore();
          case RemoteScreen.saved:
            router.push(AppRoutes.saved).ignore();
          case RemoteScreen.memorize:
            router.push(AppRoutes.memorize).ignore();
          case RemoteScreen.qibla:
            router.push(AppRoutes.qibla).ignore();
          case RemoteScreen.myWird:
            router.push(AppRoutes.myWird).ignore();
          case RemoteScreen.reminders:
            router.push(AppRoutes.reminders).ignore();
          case RemoteScreen.settings:
            router.push(AppRoutes.settings).ignore();
          case RemoteScreen.progress:
            router.push(AppRoutes.progress).ignore();
        }
    }
  }

  void open(NotificationTarget target) {
    makeWay();
    if (target case MessageTarget(:final action)) {
      _ref.read(routerProvider).go(AppRoutes.home);
      if (action != null) openAction(action);
      return;
    }
    final content = _ref.read(contentProvider);
    final router = _ref.read(routerProvider);
    final location = switch (target) {
      WirdTarget(:final kind) =>
        content.has(kind) ? AppRoutes.session(kind) : null,
      DhikrTarget(:final id) =>
        content.byId(id) == null ? null : AppRoutes.dhikr(id),
      ChapterTarget(:final chapter) =>
        content.inChapter(chapter).isEmpty ? null : AppRoutes.chapter(chapter),
      PrayerTarget() => AppRoutes.prayerTimes,
      MyWirdTarget() => AppRoutes.myWird,
      MemorizeTarget() => AppRoutes.memorize,
      KhatmaTarget() => AppRoutes.khatma,
      QuranTarget() => AppRoutes.quran,
      LibraryTarget(:final id) =>
        _ref.read(libraryBaseProvider) == null
            ? null
            : id != null && isLibraryId(id)
            ? AppRoutes.onlineItem(id)
            : AppRoutes.onlineLibrary,
      HomeTarget() || SharePictureTarget() || MessageTarget() => null,
    };
    router.go(AppRoutes.home);
    // A tab, not a screen to put on top.
    if (target is QuranTarget) return router.go(AppRoutes.quran);
    if (target case SharePictureTarget(:final id)) _share(content.byId(id));
    if (location == null) return;
    router.push(location).ignore();
    if (target case PrayerTarget(:final adhan?)) _playAdhan(adhan);
    if (target case DhikrTarget(:final id, share: true)) {
      _share(content.byId(id));
    }
  }

  /// The whole adhan, after an iPhone notification that held its beginning.
  void _playAdhan(PrayerSound sound) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        final navigator = _ref.read(navigatorKeysProvider).root.currentState;
        if (navigator == null || !navigator.context.mounted) return;
        unawaited(
          showDialog<void>(
            context: navigator.context,
            builder: (_) => AdhanPlayingDialog(sound),
          ),
        );
      })
      ..scheduleFrame();
  }

  /// A record that is no longer there leaves the user on the home screen.
  void _share(Dhikr? dhikr) {
    if (dhikr == null) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        final navigator = _ref.read(navigatorKeysProvider).root.currentState;
        if (navigator == null || !navigator.context.mounted) return;
        // Not over a sheet or dialog that was already open.
        navigator.popUntil((route) => route.settings is Page || route.isFirst);
        unawaited(showShareSheet(navigator.context, dhikr));
      })
      // Nothing may be changing on the screen to bring a frame.
      ..scheduleFrame();
  }
}
