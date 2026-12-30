import 'dart:math';

import 'package:adhkari/core/compass.dart';
import 'package:adhkari/core/qibla.dart';
import 'package:flutter_test/flutter_test.dart';

/// East, north and up.
typedef V = (double, double, double);

V _add(V a, V b) => (a.$1 + b.$1, a.$2 + b.$2, a.$3 + b.$3);
V _times(double k, V a) => (k * a.$1, k * a.$2, k * a.$3);

double _rad(double d) => d * pi / 180;

/// The rotation matrix of a phone that the user points at [heading], tipped up
/// by [tilt] (0 flat, 90 upright) and leaning by [roll] to the right, with the
/// screen turned [screen] quarters.
List<double> _matrix(
  double heading, {
  double tilt = 0,
  double roll = 0,
  int screen = 0,
}) {
  final h = _rad(heading);
  final V forward = (sin(h), cos(h), 0);
  final V side = (cos(h), -sin(h), 0);
  const V up = (0, 0, 1);
  final t = _rad(tilt);
  // The axes of the screen: its right, its top and out of it.
  var right = side;
  final top = _add(_times(cos(t), forward), _times(sin(t), up));
  var out = _add(_times(-sin(t), forward), _times(cos(t), up));
  final r = _rad(roll);
  (right, out) = (
    _add(_times(cos(r), right), _times(-sin(r), out)),
    _add(_times(sin(r), right), _times(cos(r), out)),
  );
  // The axes of the device, which do not turn with the screen.
  final (V x, V y) = switch (screen) {
    1 => (top, _times(-1, right)),
    2 => (_times(-1, right), _times(-1, top)),
    3 => (_times(-1, top), right),
    _ => (right, top),
  };
  return [
    x.$1, y.$1, out.$1, //
    x.$2, y.$2, out.$2,
    x.$3, y.$3, out.$3,
  ];
}

double _off(double? got, double wanted) => turnBetween(wanted, got!).abs();

void main() {
  test('flat, tipped and upright all give the same heading', () {
    for (var heading = 0.0; heading < 360; heading += 15) {
      for (var screen = 0; screen < 4; screen++) {
        for (final tilt in [0.0, 20.0, 44.0, 46.0, 70.0, 89.0, 90.0, 100.0]) {
          expect(
            _off(
              headingFromRotation(
                _matrix(heading, tilt: tilt, screen: screen),
                screen,
              ),
              heading,
            ),
            lessThan(1e-6),
            reason: 'heading $heading tilt $tilt screen $screen',
          );
        }
      }
    }
  });

  test('a lean does not turn a flat or an upright phone', () {
    for (var heading = 0.0; heading < 360; heading += 45) {
      for (final roll in [-25.0, -10.0, 10.0, 25.0]) {
        expect(
          _off(headingFromRotation(_matrix(heading, roll: roll), 0), heading),
          lessThan(1e-6),
        );
        // Upright, a lean swings the back of the phone itself, a little.
        for (final tilt in [30.0, 60.0]) {
          expect(
            _off(
              headingFromRotation(_matrix(heading, tilt: tilt, roll: roll), 0),
              heading,
            ),
            lessThan(30),
          );
        }
      }
    }
  });

  test('there is no jump while the phone is raised, leaning a little', () {
    for (final roll in [0.0, 15.0]) {
      var before = headingFromRotation(_matrix(123, roll: roll), 0)!;
      for (var tilt = 1.0; tilt <= 110; tilt += 1) {
        final now = headingFromRotation(
          _matrix(123, tilt: tilt, roll: roll),
          0,
        )!;
        expect(_off(now, before), lessThan(2), reason: 'tilt $tilt');
        before = now;
      }
    }
  });

  test('held on its side it goes by where the back looks', () {
    expect(
      _off(headingFromRotation(_matrix(250, tilt: 90, roll: 90), 0), 250),
      // The back has swung to the side with the lean.
      closeTo(90, 1e-6),
    );
    // The same way of holding it, seen as a turned screen, is exact.
    expect(
      _off(headingFromRotation(_matrix(250, tilt: 90, screen: 1), 1), 250),
      lessThan(1e-6),
    );
    // No jump as it goes over.
    var before = headingFromRotation(_matrix(0, tilt: 90), 0)!;
    for (var roll = 1.0; roll <= 90; roll += 1) {
      final now = headingFromRotation(_matrix(0, tilt: 90, roll: roll), 0)!;
      expect(_off(now, before), lessThan(12), reason: 'roll $roll');
      before = now;
    }
  });

  Map<Object?, Object?> event(
    double heading, {
    int ms = 0,
    double declination = 0,
    double field = 45,
    double expected = 45,
    int accuracy = 3,
    double error = -1,
    bool gyro = true,
  }) => {
    'matrix': _matrix(heading),
    'screen': 0,
    'time': ms * 1000000,
    'declination': declination,
    'field': field,
    'expected': expected,
    'accuracy': accuracy,
    'error': error,
    'gyro': gyro,
  };

  test('declination turns magnetic north into true north', () {
    final reading = CompassDecoder().read(event(359, declination: 5))!;
    expect(reading.heading, closeTo(4, 1e-6));
    expect(reading.reliable, isTrue);
  });

  test('it is smoothed by the time that passed, not by the events', () {
    double after(int events, int step) {
      final decoder = CompassDecoder()..read(event(0));
      var heading = 0.0;
      for (var i = 1; i <= events; i++) {
        heading = decoder.read(event(90, ms: i * step))!.heading;
      }
      return heading;
    }

    // 400 ms either way.
    expect(after(20, 20), closeTo(after(2, 200), 1e-6));
    expect(after(2, 200), closeTo(90 * (1 - exp(-2)), 1e-6));
    // Across north the short way, and after a pause at once.
    final decoder = CompassDecoder()..read(event(350));
    expect(_off(decoder.read(event(10, ms: 100))!.heading, 358), lessThan(3));
    expect(decoder.read(event(100, ms: 5000))!.heading, closeTo(100, 1e-6));
    // Slower without a gyroscope.
    final slow = CompassDecoder()..read(event(0, gyro: false));
    expect(slow.read(event(90, ms: 200, gyro: false))!.heading, lessThan(40));
  });

  test('a field that is not the Earth\'s is a disturbance', () {
    CompassReading one(double field) =>
        CompassDecoder().read(event(0, field: field))!;
    expect(one(45).disturbed, isFalse);
    expect(one(55).disturbed, isFalse);
    expect(one(58).disturbed, isTrue);
    expect(one(30).disturbed, isTrue);
    expect(one(90).reliable, isFalse);

    final decoder = CompassDecoder()..read(event(0));
    // One spike is smoothed away.
    expect(decoder.read(event(0, ms: 60, field: 80))!.disturbed, isFalse);
    var ms = 60;
    CompassReading hold(double field) {
      late CompassReading last;
      for (var i = 0; i < 100; i++) {
        last = decoder.read(event(0, ms: ms += 60, field: field))!;
      }
      return last;
    }

    expect(hold(80).disturbed, isTrue);
    // Between the two marks it stays as it was.
    expect(hold(45 * 1.22).disturbed, isTrue);
    expect(hold(45).disturbed, isFalse);
    expect(hold(45 * 1.22).disturbed, isFalse);
  });

  test('low accuracy comes from the sensor or from its error', () {
    bool low({int accuracy = 3, double error = -1}) => CompassDecoder()
        .read(event(0, accuracy: accuracy, error: error))!
        .lowAccuracy;
    expect(low(), isFalse);
    expect(low(accuracy: 2), isFalse);
    expect(low(accuracy: 1), isTrue);
    expect(low(accuracy: 0), isTrue);
    expect(low(error: 0.4), isFalse);
    expect(low(error: 0.7), isTrue);
    // It clears once the phone is calibrated.
    final decoder = CompassDecoder()..read(event(0, accuracy: 0));
    expect(decoder.read(event(0, ms: 60))!.lowAccuracy, isFalse);
  });
}
