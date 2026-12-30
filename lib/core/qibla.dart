/// The direction of the Kaaba from a city, and the arithmetic of compass
/// angles, without any UI. Angles are degrees clockwise from true north.
library;

import 'dart:math';

const kaabaLatitude = 21.4225;
const kaabaLongitude = 39.8262;

/// The mean radius of the Earth.
const _earthKm = 6371.0088;

/// Closer than this, the middle of a city says nothing about the direction
/// from the place where the phone is.
const qiblaUnknownWithinKm = 30.0;

/// Where the phone itself was read, only this close is the direction lost.
const qiblaUnknownFromPhoneKm = 0.3;

/// Closer than this, the place inside a city still changes the angle by several
/// degrees.
const qiblaRoughWithinKm = 150.0;

/// The initial bearing of the great circle from a place to the Kaaba, from 0 up
/// to 360, and the length of that circle.
({double bearing, double km}) qiblaFrom(double latitude, double longitude) {
  double rad(double degrees) => degrees * pi / 180;
  final from = rad(latitude);
  final to = rad(kaabaLatitude);
  final east = rad(kaabaLongitude - longitude);
  final bearing = atan2(
    sin(east) * cos(to),
    cos(from) * sin(to) - sin(from) * cos(to) * cos(east),
  );
  final half =
      pow(sin((to - from) / 2), 2) +
      cos(from) * cos(to) * pow(sin(east / 2), 2);
  return (
    bearing: normalizeDegrees(bearing * 180 / pi),
    km: 2 * _earthKm * asin(min(1, sqrt(half))),
  );
}

/// The same angle from 0 up to 360.
double normalizeDegrees(double degrees) {
  final turned = degrees % 360;
  // A tiny negative angle rounds up to 360.
  return turned >= 360 ? 0 : turned;
}

/// The shortest turn from [from] to [to], from -180 up to 180. Positive is
/// clockwise, which is a turn to the right.
double turnBetween(double from, double to) => (to - from + 180) % 360 - 180;

/// Moves [previous] a [share] of the way to [next], across north when that is
/// the shorter way.
double smoothHeading(double? previous, double next, {double share = 0.25}) =>
    previous == null
    ? normalizeDegrees(next)
    : normalizeDegrees(previous + turnBetween(previous, next) * share);

/// How close the phone has to point to count as facing the qibla.
const alignedWithin = 5.0;

/// How far it has to turn away to stop counting, so that a trembling hand does
/// not switch the state on and off.
const alignedUntil = 7.0;

bool isAligned(double heading, double bearing, {required bool was}) =>
    turnBetween(heading, bearing).abs() <= (was ? alignedUntil : alignedWithin);

/// Where the sun is, seen from a place at a moment: degrees clockwise from
/// true north, and degrees above the horizon (without the bending of the air).
///
/// The approximate solar coordinates of the Astronomical Almanac, as the US
/// Naval Observatory publishes them, good to a few hundredths of a degree
/// between 1950 and 2050.
({double azimuth, double altitude}) sunAt(
  double latitude,
  double longitude,
  DateTime time,
) {
  double rad(double degrees) => degrees * pi / 180;
  double deg(double radians) => radians * 180 / pi;
  // Days since noon on 2000-01-01, the epoch J2000.
  final n = time.millisecondsSinceEpoch / Duration.millisecondsPerDay - 10957.5;
  final anomaly = rad(normalizeDegrees(357.529 + 0.98560028 * n));
  final mean = normalizeDegrees(280.459 + 0.98564736 * n);
  final ecliptic = rad(mean + 1.915 * sin(anomaly) + 0.020 * sin(2 * anomaly));
  final tilt = rad(23.439 - 0.00000036 * n);
  final ascension = deg(atan2(cos(tilt) * sin(ecliptic), cos(ecliptic)));
  final declination = asin(sin(tilt) * sin(ecliptic));
  // Greenwich mean sidereal time, in degrees.
  final sidereal = normalizeDegrees(280.46061837 + 360.98564736629 * n);
  final hour = rad(sidereal + longitude - ascension);
  final phi = rad(latitude);
  final altitude = asin(
    sin(phi) * sin(declination) + cos(phi) * cos(declination) * cos(hour),
  );
  final azimuth = atan2(
    -sin(hour) * cos(declination),
    sin(declination) * cos(phi) - cos(declination) * cos(hour) * sin(phi),
  );
  return (azimuth: normalizeDegrees(deg(azimuth)), altitude: deg(altitude));
}

/// The sun helps to check the compass only while it throws a clear shadow and
/// is not overhead, where its direction is hard to tell.
bool sunHelps(double altitude) => altitude >= 5 && altitude <= 70;
