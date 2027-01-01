import 'dart:async';

import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/reminders/adhan_screen.dart';
import 'package:adhkari/features/reminders/notification_target.dart';
import 'package:adhkari/features/reminders/reminder_ask.dart';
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

  void open(NotificationTarget target) {
    makeWay();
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
      LibraryTarget(:final id) =>
        _ref.read(libraryBaseProvider) == null
            ? null
            : id != null && isLibraryId(id)
            ? AppRoutes.onlineItem(id)
            : AppRoutes.onlineLibrary,
      HomeTarget() || SharePictureTarget() => null,
    };
    router.go(AppRoutes.home);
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
