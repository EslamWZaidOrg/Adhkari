/// The location of the phone, when the user asks the app to read it. It is
/// read on the phone, stored on the phone and sent nowhere.
library;

import 'dart:math';

import 'package:adhkari/core/prayer_times.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One answer of the phone.
class LocationFix {
  const LocationFix(this.latitude, this.longitude, {this.altitude});

  final double latitude;
  final double longitude;

  /// Metres, when the phone knows it.
  final double? altitude;
}

enum LocationFailure {
  /// The user said no this time.
  denied,

  /// Android does not ask any more; only the settings of the app can.
  deniedForever,

  /// Location is turned off on the phone.
  off,

  /// Nothing arrived in time.
  notFound,

  /// The screen that asked was closed.
  cancelled,
}

class LocationException implements Exception {
  const LocationException(this.failure);

  final LocationFailure failure;

  @override
  String toString() => 'LocationException(${failure.name})';
}

/// The other side is DeviceLocation.kt.
abstract class LocationSource {
  /// Reads the location once. With [ask] the permission is asked for when it
  /// is not held; without it nothing is ever shown to the user.
  Future<LocationFix> find({required bool ask});

  Future<void> cancel();

  /// Whether the app already holds a location permission.
  Future<bool> permitted();

  Future<void> openAppSettings();

  Future<void> openLocationSettings();
}

class PlatformLocation implements LocationSource {
  static const _channel = MethodChannel('adhkari/location');

  @override
  Future<LocationFix> find({required bool ask}) async {
    try {
      final values = await _channel.invokeMapMethod<String, Object?>('find', {
        'ask': ask,
      });
      return LocationFix(
        (values!['latitude']! as num).toDouble(),
        (values['longitude']! as num).toDouble(),
        altitude: (values['altitude'] as num?)?.toDouble(),
      );
    } on PlatformException catch (e) {
      throw LocationException(
        LocationFailure.values.asNameMap()[e.code] ?? LocationFailure.notFound,
      );
    } on MissingPluginException {
      throw const LocationException(LocationFailure.notFound);
    }
  }

  @override
  Future<void> cancel() => _channel.invokeMethod('cancel');

  @override
  Future<bool> permitted() async =>
      await _channel.invokeMethod<bool>('permitted') ?? false;

  @override
  Future<void> openAppSettings() => _channel.invokeMethod('appSettings');

  @override
  Future<void> openLocationSettings() =>
      _channel.invokeMethod('locationSettings');
}

final locationProvider = Provider<LocationSource>((ref) => PlatformLocation());

/// Older than this, an automatic location is read again when the app opens.
const locationStaleAfter = Duration(hours: 6);

/// A new reading closer than this to the stored place changes nothing, so that
/// times and reminders do not move with every walk.
const locationMovesBeyondKm = 3.0;

/// Farther than this from every city of the list, the name of the nearest one
/// says little.
const farFromCitiesKm = 60.0;

const _earthKm = 6371.0088;

/// The length of the great circle between two places.
double kmBetween(double lat1, double lon1, double lat2, double lon2) {
  double rad(double degrees) => degrees * pi / 180;
  final half =
      pow(sin(rad(lat2 - lat1) / 2), 2) +
      cos(rad(lat1)) * cos(rad(lat2)) * pow(sin(rad(lon2 - lon1) / 2), 2);
  return 2 * _earthKm * asin(min(1, sqrt(half)));
}

/// Three decimals are about a hundred metres: enough for times and direction,
/// and not a record of which house the user is in.
double roundedDegrees(double degrees) => (degrees * 1000).round() / 1000;

/// The place of [fix] as the app stores it: the exact point, with the name,
/// country and time zone of the nearest city of the list.
City placeFor(LocationFix fix, CityList list, DateTime now) {
  final latitude = roundedDegrees(fix.latitude);
  final longitude = roundedDegrees(fix.longitude);
  double away(City c) =>
      kmBetween(latitude, longitude, c.latitude, c.longitude);
  var nearest = list.cities.first;
  var best = away(nearest);
  City? zoned;
  var zonedAway = double.infinity;
  for (final city in list.cities) {
    final km = away(city);
    if (km < best) {
      nearest = city;
      best = km;
    }
    if (city.timeZone.isNotEmpty && km < zonedAway) {
      zoned = city;
      zonedAway = km;
    }
  }
  return City(
    name: nearest.name,
    nameAr: nearest.nameAr,
    country: nearest.country,
    latitude: latitude,
    longitude: longitude,
    // Some cities of the list come without one.
    timeZone: nearest.timeZone.isNotEmpty
        ? nearest.timeZone
        : zoned?.country == nearest.country
        ? zoned!.timeZone
        : '',
    locatedAt: now,
    nearKm: best.roundToDouble(),
    altitude: fix.altitude?.roundToDouble(),
  );
}

/// The settings after the user, or the phone, says that it is [place]. The method and the
/// minutes the user added stay while the country is the same.
PrayerSettings relocate(PrayerSettings? old, City place) {
  if (old == null) return PrayerSettings.forCity(place);
  if (old.city.country == place.country) return old.copyWith(city: place);
  return PrayerSettings.forCity(place).copyWith(hanafi: old.hanafi);
}

/// Whether an automatic location is old enough to be read again.
bool isStale(City city, DateTime now) {
  final at = city.locatedAt;
  // A clock that was turned back must not stop the refresh for good.
  return at != null &&
      (now.difference(at) >= locationStaleAfter || at.isAfter(now));
}

/// The stored place after a quiet reading: it stays where it was, only marked
/// fresh, unless the phone is farther than [locationMovesBeyondKm].
City refreshed(City old, City reading) =>
    kmBetween(
          old.latitude,
          old.longitude,
          reading.latitude,
          reading.longitude,
        ) >
        locationMovesBeyondKm
    ? reading
    : old.seenAt(reading.locatedAt!);
