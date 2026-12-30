import 'dart:math';

import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/qibla.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where the phone points.
class CompassReading {
  const CompassReading(
    this.heading, {
    this.lowAccuracy = false,
    this.disturbed = false,
  });

  /// Degrees clockwise from true north.
  final double heading;

  /// The phone says that its magnetometer needs to be calibrated.
  final bool lowAccuracy;

  /// The magnetic field here is not that of the Earth at this place: metal or
  /// a magnet is near, and the heading can be wrong by any amount.
  final bool disturbed;

  /// Whether the direction can be trusted.
  bool get reliable => !lowAccuracy && !disturbed;
}

/// The readings of the compass near [City]. The sensor runs only while the
/// stream is listened to. A phone without one gives an error.
typedef CompassSource = Stream<CompassReading> Function(City city);

/// Where the user points the phone, from magnetic north, out of the rotation
/// matrix of Android: nine numbers, row by row, from the axes of the device to
/// east, north and up. [screen] is how the screen is turned, in quarters.
///
/// With the phone flat this is where the top of the screen points; held
/// upright it is where the back of the phone looks. Both follow from the axis
/// that runs to the right of the screen: it stays level however far the phone
/// is tipped, and "up × right" is forward. So there is no jump between the two,
/// which the azimuth of SensorManager.getOrientation has near upright.
///
/// Only when that axis itself stands up, the phone held on its side, the
/// direction the back looks takes over, gradually.
double? headingFromRotation(List<double> r, int screen) {
  // The right of the screen, in the axes of the device.
  final (dx, dy) = switch (screen % 4) {
    1 => (0.0, -1.0),
    2 => (-1.0, 0.0),
    3 => (0.0, 1.0),
    _ => (1.0, 0.0),
  };
  final rightEast = r[0] * dx + r[1] * dy;
  final rightNorth = r[3] * dx + r[4] * dy;
  final level = sqrt(rightEast * rightEast + rightNorth * rightNorth);
  var east = 0.0;
  var north = 0.0;
  // How much the right axis is trusted, from 0 to 1.
  final trust = ((level - 0.35) / 0.35).clamp(0.0, 1.0);
  if (trust > 0) {
    east += trust * -rightNorth / level;
    north += trust * rightEast / level;
  }
  if (trust < 1) {
    // The back of the phone, the other way than the z axis.
    final backEast = -r[2];
    final backNorth = -r[5];
    final length = sqrt(backEast * backEast + backNorth * backNorth);
    if (length > 1e-6) {
      east += (1 - trust) * backEast / length;
      north += (1 - trust) * backNorth / length;
    }
  }
  if (east * east + north * north < 1e-12) return null;
  return normalizeDegrees(atan2(east, north) * 180 / pi);
}

/// Turns the raw events of Compass.kt into readings, smoothed by time and not
/// by how often a phone sends them.
class CompassDecoder {
  /// Above this share of difference from the field of the Earth something near
  /// is disturbing it, and it counts as gone again under [calmAgain].
  static const disturbedBeyond = 0.25;
  static const calmAgain = 0.20;

  /// About 30 degrees of estimated error.
  static const maxErrorRadians = 0.52;

  /// SensorManager.SENSOR_STATUS_ACCURACY_LOW.
  static const _lowStatus = 1;

  double? _heading;
  double? _off;
  int? _time;
  bool _disturbed = false;

  /// Null for an event that says nothing about the direction.
  CompassReading? read(Map<Object?, Object?> event) {
    final matrix = [
      for (final v in event['matrix']! as List<Object?>) (v! as num).toDouble(),
    ];
    final magnetic = headingFromRotation(matrix, event['screen']! as int);
    if (magnetic == null) return null;
    final time = event['time']! as int;
    // Sensor time is in nanoseconds.
    var passed = _time == null ? null : (time - _time!) / 1e9;
    _time = time;
    // After a pause there is nothing to smooth from.
    if (passed != null && (passed < 0 || passed > 1)) passed = null;

    double share(double seconds) =>
        passed == null ? 1 : 1 - exp(-passed / seconds);

    final declination = (event['declination']! as num).toDouble();
    final heading = smoothHeading(
      passed == null ? null : _heading,
      magnetic + declination,
      // Without a gyroscope the readings tremble more.
      share: share(event['gyro'] == true ? 0.2 : 0.6),
    );
    _heading = heading;

    final field = (event['field'] as num?)?.toDouble() ?? 0;
    final expected = (event['expected'] as num?)?.toDouble() ?? 0;
    if (field > 0 && expected > 0) {
      final off = (field - expected).abs() / expected;
      final old = passed == null ? null : _off;
      _off = old == null ? off : old + (off - old) * share(0.8);
      _disturbed = _off! > (_disturbed ? calmAgain : disturbedBeyond);
    }

    final accuracy = event['accuracy'] as int?;
    final error = (event['error'] as num?)?.toDouble() ?? -1;
    return CompassReading(
      heading,
      lowAccuracy:
          (accuracy != null && accuracy <= _lowStatus) ||
          error > maxErrorRadians,
      disturbed: _disturbed,
    );
  }
}

/// The other side is Compass.kt. The place is what turns magnetic north into
/// true north, and says how strong the field of the Earth is there.
Stream<CompassReading> _platformCompass(City city) {
  final decoder = CompassDecoder();
  return const EventChannel('adhkari/compass')
      .receiveBroadcastStream({
        'latitude': city.latitude,
        'longitude': city.longitude,
        'altitude': city.altitude ?? 0,
      })
      .map((event) => decoder.read(event as Map<Object?, Object?>))
      .where((reading) => reading != null)
      .cast<CompassReading>();
}

final compassProvider = Provider<CompassSource>((ref) => _platformCompass);
