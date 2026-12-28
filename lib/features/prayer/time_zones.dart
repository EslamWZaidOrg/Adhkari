import 'package:adhkari/core/prayer_times.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

Duration? _offsetIn(String timeZone, DateTime at) {
  if (tz.timeZoneDatabase.locations.length < 2) tz_data.initializeTimeZones();
  final location = tz.timeZoneDatabase.locations[timeZone];
  return location == null
      ? null
      : tz.TZDateTime.from(at, location).timeZoneOffset;
}

/// Whether the clock in [city] shows another time than the phone.
bool isOtherTimeZone(City city, DateTime now) {
  final offset = _offsetIn(city.timeZone, now);
  return offset != null && offset != now.timeZoneOffset;
}

/// Puts the cities that share the phone's clock in winter and summer first,
/// since the user is most likely in one of them.
List<City> nearbyFirst(List<City> cities, DateTime now) {
  final seasons = [DateTime(now.year), DateTime(now.year, 7)];
  final shares = <String, bool>{};
  bool isNear(City city) => shares[city.timeZone] ??= seasons.every(
    (at) => _offsetIn(city.timeZone, at) == at.timeZoneOffset,
  );
  return [...cities.where(isNear), ...cities.where((c) => !isNear(c))];
}
