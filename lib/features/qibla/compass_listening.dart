/// Listening to the compass while, and only while, it can be seen.
library;

import 'dart:async';

import 'package:adhkari/core/compass.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/qibla.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// One sensor for all who listen. The phone has a single compass channel: a
/// second subscription to it, cancelled by the first, would stop both.
class CompassHub {
  CompassHub(this._source);

  final CompassSource _source;
  City? _city;
  StreamSubscription<CompassReading>? _sensor;

  late final _readings = StreamController<CompassReading>.broadcast(
    sync: true,
    onListen: _start,
    onCancel: _stop,
  );

  Stream<CompassReading> call(City city) {
    final moved =
        _city?.latitude != city.latitude || _city?.longitude != city.longitude;
    _city = city;
    if (moved && _sensor != null) {
      _stop();
      _start();
    }
    return _readings.stream;
  }

  void _start() =>
      _sensor = _source(_city!)
          .listen(_readings.add, onError: _readings.addError);

  void _stop() {
    _sensor?.cancel();
    _sensor = null;
  }
}

final compassHubProvider = Provider(
  (ref) => CompassHub(ref.watch(compassProvider)),
);

/// The qibla of [city] and where the phone points. It listens while the widget
/// is visible: not on a tab that is not shown, not under another screen and not
/// while the app is in the background.
mixin CompassListening<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  City get city;

  late final qibla = qiblaFrom(city.latitude, city.longitude);

  /// False so close to Makkah that the place says nothing about the direction:
  /// a whole city, or a few hundred metres where the phone itself was read.
  bool get known =>
      qibla.km >=
      (city.located ? qiblaUnknownFromPhoneKm : qiblaUnknownWithinKm);

  /// Null until the compass says something.
  double? heading;
  bool lowAccuracy = false;

  /// Metal or a magnet is near.
  bool disturbed = false;
  bool noCompass = false;

  /// Facing the qibla with a reading that can be trusted.
  bool aligned = false;

  /// The heading is within reach of the qibla, trusted or not.
  bool near = false;

  StreamSubscription<CompassReading>? _readings;
  late final AppLifecycleListener _lifecycle;
  bool _hidden = false;
  bool _visible = true;

  /// Called with each reading, before the widget is built again. [changed] says
  /// that [aligned] is not what it was.
  void heard(double heading, {required bool aligned, required bool changed}) {}

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () {
        _hidden = true;
        _listenIfVisible();
      },
      onShow: () {
        _hidden = false;
        _listenIfVisible();
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A tab that is not shown, and a route under an opaque one, do not tick.
    _visible =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    _listenIfVisible();
  }

  void _listenIfVisible() {
    final wanted = known && _visible && !_hidden && !noCompass;
    if (!wanted) {
      _readings?.cancel();
      _readings = null;
      return;
    }
    _readings ??= ref
        .read(compassHubProvider)(city)
        .listen(
          _onReading,
          onError: (Object _) {
            setState(() {
              noCompass = true;
              heading = null;
              aligned = false;
              near = false;
            });
            _listenIfVisible();
          },
        );
  }

  void _onReading(CompassReading reading) {
    // Already smoothed by time, in CompassDecoder.
    final next = reading.heading;
    final close = isAligned(next, qibla.bearing, was: near);
    final now = close && reading.reliable;
    final changed = now != aligned;
    lowAccuracy = reading.lowAccuracy;
    disturbed = reading.disturbed;
    near = close;
    heard(next, aligned: now, changed: changed);
    setState(() {
      heading = next;
      aligned = now;
    });
  }

  @override
  void dispose() {
    _readings?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }
}
