import 'dart:io';
import 'dart:math';

import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/core/qibla.dart';
import 'package:flutter_test/flutter_test.dart';

/// The bearing from vectors, not from the formula of the app: the direction of
/// the Kaaba seen from the centre of the Earth, projected on the east and north
/// of the place.
double _byVectors(double latitude, double longitude) {
  (double, double, double) point(double lat, double lon) {
    final a = lat * pi / 180;
    final o = lon * pi / 180;
    return (cos(a) * cos(o), cos(a) * sin(o), sin(a));
  }

  final (kx, ky, kz) = point(21.4225, 39.8262);
  final a = latitude * pi / 180;
  final o = longitude * pi / 180;
  final east = -sin(o) * kx + cos(o) * ky;
  final north = -sin(a) * cos(o) * kx - sin(a) * sin(o) * ky + cos(a) * kz;
  return (atan2(east, north) * 180 / pi + 360) % 360;
}

const _capitals = [
  'Cairo', 'Giza', 'Alexandria', 'Benha', 'Shibin el Kom', 'Tanta', //
  'El Mansura', 'Zagazig', 'Damanhûr', 'Kafr el Sheikh', 'Dumyat',
  'Bur Said', 'Ismaïlia', 'Suez', 'El Arish', 'El Tur', 'El Faiyum',
  'Beni Suef', 'El Minya', 'Asyut', 'Sohag', 'Qena', 'Luxor', 'Aswan',
  'Hurghada', 'El Kharga', 'Matruh',
];

const _world = [
  'London', 'Paris', 'Berlin', 'Moscow', 'Istanbul', 'Riyadh', 'Dubai', //
  'Baghdad', 'Tehran', 'Karachi', 'Delhi', 'Jakarta', 'Tokyo', 'Sydney',
  'New York', 'Los Angeles', 'São Paulo', 'Cape Town', 'Lagos', 'Casablanca',
];

void main() {
  test('the qibla of every governorate and of twenty cities of the world', () {
    final list = CityList.parse(File('assets/cities.tsv').readAsStringSync());
    expect(_capitals, hasLength(27));
    expect(_world, hasLength(20));
    for (final name in [..._capitals, ..._world]) {
      final city = list.cities.firstWhere((c) => c.name == name);
      expect(
        qiblaFrom(city.latitude, city.longitude).bearing,
        closeTo(_byVectors(city.latitude, city.longitude), 0.05),
        reason: name,
      );
    }
  });

  // Values of the package "ephem" (XEphem), without refraction: latitude,
  // longitude, time, azimuth, altitude.
  test('the sun is where an independent calculation puts it', () {
    const sun = [
      (30.0444, 31.2357, '2026-03-20T07:00:00Z', 116.212, 37.163),
      (30.0444, 31.2357, '2026-06-21T14:30:00Z', 281.556, 29.543),
      (30.0444, 31.2357, '2026-12-21T09:15:00Z', 169.228, 35.742),
      (30.0444, 31.2357, '2027-09-01T03:00:00Z', 75.717, -7.554),
      (51.5074, -0.1278, '2026-03-20T07:00:00Z', 100.320, 7.944),
      (51.5074, -0.1278, '2026-06-21T14:30:00Z', 239.344, 50.165),
      (51.5074, -0.1278, '2026-12-21T09:15:00Z', 142.779, 6.917),
      (-33.87, 151.21, '2026-03-20T07:00:00Z', 278.775, 13.026),
      (-33.87, 151.21, '2026-12-21T09:15:00Z', 239.372, -2.559),
      (-33.87, 151.21, '2027-09-01T03:00:00Z', 337.064, 45.042),
    ];
    for (final (lat, lon, time, azimuth, altitude) in sun) {
      final at = sunAt(lat, lon, DateTime.parse(time));
      expect(
        turnBetween(at.azimuth, azimuth).abs(),
        lessThan(0.1),
        reason: '$lat $time',
      );
      expect(at.altitude, closeTo(altitude, 0.1), reason: '$lat $time');
    }
    expect(sunHelps(4), isFalse);
    expect(sunHelps(30), isTrue);
    expect(sunHelps(75), isFalse);
  });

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
