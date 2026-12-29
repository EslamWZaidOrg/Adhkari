import 'package:adhkari/core/prayer_times.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where the top of the phone points.
class CompassReading {
  const CompassReading(this.heading, {this.lowAccuracy = false});

  /// Degrees clockwise from true north.
  final double heading;

  /// The phone says that its magnetometer needs to be calibrated.
  final bool lowAccuracy;
}

/// The readings of the compass near [City]. The sensor runs only while the
/// stream is listened to. A phone without one gives an error.
typedef CompassSource = Stream<CompassReading> Function(City city);

/// The other side is Compass.kt. The city is what turns magnetic north into
/// true north.
Stream<CompassReading> _platformCompass(City city) =>
    const EventChannel('adhkari/compass')
        .receiveBroadcastStream({
          'latitude': city.latitude,
          'longitude': city.longitude,
        })
        .map((event) {
          final values = event as Map<Object?, Object?>;
          return CompassReading(
            (values['heading']! as num).toDouble(),
            lowAccuracy: values['low'] == true,
          );
        });

final compassProvider = Provider<CompassSource>((ref) => _platformCompass);
