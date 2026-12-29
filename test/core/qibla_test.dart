import 'package:adhkari/core/qibla.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The expected values are the geodesics on the WGS84 ellipsoid from
  // GeographicLib (Python package "geographiclib", Geodesic.WGS84.Inverse) to
  // 21.4225 N, 39.8262 E. The app works on a sphere, which differs from the
  // ellipsoid by a fraction of a degree.
  const cities = {
    'Cairo': (30.0519, 31.2480, 136.05, 1285.4),
    'London': (51.5019, -0.1187, 118.87, 4793.9),
    'Jakarta': (-6.1725, 106.8275, 295.02, 7918.7),
    'New York': (40.7519, -73.9820, 58.41, 10319.9),
    'Cape Town': (-33.9181, 18.4330, 23.46, 6531.0),
    'Jeddah': (21.5188, 39.2173, 99.48, 64.0),
  };
  for (final MapEntry(key: name, value: (lat, lon, bearing, km))
      in cities.entries) {
    test('the qibla from $name', () {
      final qibla = qiblaFrom(lat, lon);
      expect(qibla.bearing, closeTo(bearing, 0.3));
      expect(qibla.km, closeTo(km, km * 0.005));
    });
  }

  test('next to the Kaaba the city does not tell the direction', () {
    final makkah = qiblaFrom(21.4320, 39.8181);
    expect(makkah.km, closeTo(1.35, 0.05));
    expect(makkah.km, lessThan(qiblaUnknownWithinKm));
    final there = qiblaFrom(kaabaLatitude, kaabaLongitude);
    expect(there.km, 0);
    expect(there.bearing, inInclusiveRange(0, 360));
    // Due south of it, the Kaaba is to the north.
    expect(qiblaFrom(20, kaabaLongitude).bearing, closeTo(0, 1e-9));
    expect(qiblaFrom(23, kaabaLongitude).bearing, closeTo(180, 1e-9));
  });

  test('turns take the shorter way, across north too', () {
    expect(turnBetween(350, 10), 20);
    expect(turnBetween(10, 350), -20);
    expect(turnBetween(0, 180), -180);
    expect(turnBetween(90, 90), 0);
    expect(normalizeDegrees(-30), 330);
    expect(normalizeDegrees(720), 0);
    expect(normalizeDegrees(-1e-15), 0);
  });

  test('smoothing does not go the long way round', () {
    expect(smoothHeading(null, 359), 359);
    expect(smoothHeading(359, 3, share: 0.5), closeTo(1, 1e-9));
    expect(smoothHeading(2, 358, share: 0.25), closeTo(1, 1e-9));
    expect(smoothHeading(1, 357, share: 0.5), closeTo(359, 1e-9));
    var heading = 350.0;
    for (var i = 0; i < 50; i++) {
      heading = smoothHeading(heading, 20);
      expect(turnBetween(heading, 20).abs(), lessThanOrEqualTo(30));
    }
    expect(heading, closeTo(20, 0.01));
  });

  test('aligned within five degrees, and until seven', () {
    expect(isAligned(131.1, 136, was: false), isTrue);
    expect(isAligned(130, 136, was: false), isFalse);
    expect(isAligned(130, 136, was: true), isTrue);
    expect(isAligned(128, 136, was: true), isFalse);
    expect(isAligned(357, 1, was: false), isTrue);
  });
}
