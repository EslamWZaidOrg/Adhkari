import 'dart:async';

import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/database.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/online_library/library_repository.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/remote/remote_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What holds now, and the messages that were closed.
typedef RemoteState = ({RemoteApp app, Set<String> handled});

class RemoteNotifier extends Notifier<RemoteState> {
  @override
  RemoteState build() {
    scheduleMicrotask(_load);
    return (app: const RemoteApp(), handled: const {});
  }

  Future<void> _load() async {
    if (!ref.mounted) return;
    final db = ref.read(databaseProvider);
    _show(await readRemote(db), await readIds(db, remoteHandledKey));
  }

  void _show(StoredRemote stored, Set<String> handled) {
    if (!ref.mounted) return;
    state = (app: stored.at(ref.read(clockProvider)()), handled: handled);
  }

  /// Takes what the background job may have kept, then asks the server when it
  /// is time.
  Future<void> refresh({bool force = false}) async {
    final transport = ref.read(libraryTransportProvider);
    final base = ref.read(libraryBaseProvider);
    if (transport == null || base == null) return;
    final db = ref.read(databaseProvider);
    await _load();
    if (!ref.mounted) return;
    final stored = await fetchRemote(
      db,
      transport,
      base,
      ref.read(clockProvider)(),
      force: force,
    );
    _show(stored, await readIds(db, remoteHandledKey));
  }

  /// Closed or used: never shown again.
  Future<void> handle(String id) async {
    state = (app: state.app, handled: {...state.handled, id});
    await addId(ref.read(databaseProvider), remoteHandledKey, id);
  }
}

final remoteAppProvider = NotifierProvider<RemoteNotifier, RemoteState>(
  RemoteNotifier.new,
);

/// Whether a feature is on, and why not.
final remoteSwitchProvider = Provider.family<RemoteSwitch, RemoteFeature>(
  (ref, feature) =>
      ref.watch(remoteAppProvider.select((s) => s.app.switches[feature])) ??
      RemoteSwitch.shipped,
);

/// The Hijri correction in force. Use it as
/// `hijriDateOf(date, adjustment: ref.watch(remoteHijriProvider)(date))`.
final remoteHijriProvider = Provider<int Function(DateTime date)>((ref) {
  final corrections = ref.watch(remoteAppProvider.select((s) => s.app.hijri));
  final chosen = ref.watch(settingsProvider.select((s) => s.hijriChosen));
  final own = ref.watch(settingsProvider.select((s) => s.hijriAdjustment));
  final country = ref.watch(
    settingsProvider.select((s) => s.prayer?.city.country),
  );
  // The user's own correction always wins.
  return (date) => chosen ? own : remoteHijriDays(corrections, country, date);
});
