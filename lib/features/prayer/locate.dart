/// Finding the place of the phone: the button that asks for it, and the quiet
/// refresh when the app is opened.
library;

import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/location.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/prayer/city_screen.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

final locatorProvider = Provider(Locator.new);

class Locator {
  Locator(this._ref);

  final Ref _ref;
  bool _refreshing = false;

  Future<CityList> _cities() async {
    // Held while it is read, and dropped afterwards.
    final held = _ref.listen(cityListProvider.future, (_, _) {});
    try {
      return await held.read();
    } finally {
      held.close();
    }
  }

  /// Asks the phone where it is, because the user tapped for it, and follows
  /// it. Throws a [LocationException] when the phone cannot say.
  Future<void> locate() async {
    final fix = await _ref.read(locationProvider).find(ask: true);
    final list = await _cities();
    final place = placeFor(fix, list, _ref.read(clockProvider)());
    await _ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(prayer: relocate(s.prayer, place)));
  }

  /// When the app opens: reads an automatic location again if it is old. It
  /// never asks for anything and says nothing when it fails.
  Future<void> refreshQuietly() async {
    final city = _ref.read(settingsProvider).prayer?.city;
    final now = _ref.read(clockProvider)();
    if (city == null || !isStale(city, now) || _refreshing) return;
    _refreshing = true;
    try {
      final source = _ref.read(locationProvider);
      if (!await source.permitted()) return;
      final fix = await source.find(ask: false);
      final list = await _cities();
      // The user may have chosen something else in the meantime.
      final current = _ref.read(settingsProvider).prayer;
      if (current == null || !identical(current.city, city)) return;
      final next = refreshed(city, placeFor(fix, list, now));
      await _ref
          .read(settingsProvider.notifier)
          .change((s) => s.copyWith(prayer: relocate(current, next)));
    } on Exception {
      // The stored place stays; the next opening tries again.
    } finally {
      _refreshing = false;
    }
  }
}

/// "حدّد مكاني تلقائي", or, when [compact], a small button next to the name of
/// the place: with words while the city was chosen by hand, and an icon that
/// reads the location again afterwards. It says why when it cannot, and offers
/// what helps.
class LocateButton extends ConsumerStatefulWidget {
  const LocateButton({
    this.compact = false,
    this.again = false,
    this.onFound,
    super.key,
  });

  final bool compact;

  /// Whether the place already comes from the phone.
  final bool again;
  final VoidCallback? onFound;

  @override
  ConsumerState<LocateButton> createState() => _LocateButtonState();
}

class _LocateButtonState extends ConsumerState<LocateButton>
    with AutomaticKeepAliveClientMixin {
  bool _busy = false;
  LocationFailure? _failure;

  /// Kept to cancel with, when the screen closes while it is searching.
  LocationSource? _searching;

  /// Scrolling a list away while it is searching must not lose the answer.
  @override
  bool get wantKeepAlive => _busy;

  @override
  void dispose() {
    unawaited(_searching?.cancel());
    super.dispose();
  }

  Future<void> _locate() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final source = ref.read(locationProvider);
    setState(() {
      _busy = true;
      _failure = null;
    });
    updateKeepAlive();
    _searching = source;
    LocationFailure? failure;
    try {
      await ref.read(locatorProvider).locate();
    } on LocationException catch (e) {
      failure = e.failure;
    } finally {
      _searching = null;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failure = failure == LocationFailure.cancelled ? null : failure;
    });
    updateKeepAlive();
    if (failure == null) {
      widget.onFound?.call();
      if (widget.compact) {
        messenger?.showSnackBar(SnackBar(content: Text(l10n.locUpdated)));
      }
    } else if (widget.compact && failure != LocationFailure.cancelled) {
      final help = _help(l10n, failure, source);
      messenger?.showSnackBar(
        SnackBar(
          content: Text(_words(l10n, failure)),
          persist: false,
          action: help == null
              ? null
              : SnackBarAction(label: help.$1, onPressed: help.$2),
        ),
      );
    }
  }

  String _words(AppLocalizations l10n, LocationFailure failure) =>
      switch (failure) {
        LocationFailure.denied => l10n.locDenied,
        LocationFailure.deniedForever => l10n.locDeniedForever,
        LocationFailure.off => l10n.locOff,
        LocationFailure.notFound ||
        LocationFailure.cancelled => l10n.locNotFound,
      };

  /// The settings screen that can undo [failure], if there is one.
  (String, VoidCallback)? _help(
    AppLocalizations l10n,
    LocationFailure failure,
    LocationSource source,
  ) => switch (failure) {
    LocationFailure.deniedForever => (
      l10n.locOpenAppSettings,
      () => unawaited(source.openAppSettings()),
    ),
    LocationFailure.off => (
      l10n.locOpenLocationSettings,
      () => unawaited(source.openLocationSettings()),
    ),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    const spinner = SizedBox.square(
      dimension: 20,
      child: CircularProgressIndicator(strokeWidth: 2),
    );
    if (widget.compact && !widget.again) {
      return TextButton.icon(
        onPressed: _busy ? null : _locate,
        icon: _busy ? spinner : const Icon(AppIcons.myLocation, size: 20),
        label: Text(_busy ? l10n.locFinding : l10n.locFind),
      );
    }
    if (widget.compact) {
      return IconButton(
        onPressed: _busy ? null : _locate,
        tooltip: _busy ? l10n.locFinding : l10n.locRefresh,
        color: context.colors.gold,
        icon: _busy ? spinner : const Icon(AppIcons.refresh),
      );
    }
    final failure = _failure;
    final help = failure == null
        ? null
        : _help(l10n, failure, ref.read(locationProvider));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: _busy ? null : _locate,
          icon: _busy ? spinner : const Icon(AppIcons.myLocation),
          label: Text(
            _busy ? l10n.locFinding : l10n.locFind,
            textAlign: TextAlign.center,
          ),
        ),
        if (failure != null) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              _words(l10n, failure),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          if (help != null)
            TextButton(onPressed: help.$2, child: Text(help.$1)),
        ],
      ],
    );
  }
}
