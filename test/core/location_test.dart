import 'dart:io';

import 'package:adhkari/core/location.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:flutter_test/flutter_test.dart';

final list = CityList.parse(File('assets/cities.tsv').readAsStringSync());
final now = DateTime(2026, 3, 10, 9);

City city(String name) => list.cities.firstWhere((c) => c.name == name);

void main() {
  test('the exact point is kept, with the names of the nearest city', () {
    final place = placeFor(
      const LocationFix(30.812345, 31.012987, altitude: 14.4),
      list,
      now,
    );
    expect(place.name, 'Tanta');
    expect(place.nameAr, 'طنطا');
    expect(place.country, 'EGY');
    expect(place.timeZone, 'Africa/Cairo');
    expect(place.latitude, 30.812);
    expect(place.longitude, 31.013);
    expect(place.located, isTrue);
    expect(place.locatedAt, now);
    expect(place.nearKm, inInclusiveRange(1, 4));
    expect(place.altitude, 14);
  });

  test('a city without a time zone borrows one of its country', () {
    final hurghada = city('Hurghada');
    expect(hurghada.timeZone, isEmpty);
    final place = placeFor(
      LocationFix(hurghada.latitude, hurghada.longitude),
      list,
      now,
    );
    expect(place.name, 'Hurghada');
    expect(place.timeZone, 'Africa/Cairo');
  });

  test('far from every city it says how far', () {
    // The open desert in the south west of Egypt.
    final place = placeFor(const LocationFix(23.0, 27.0), list, now);
    expect(place.nearKm, greaterThan(farFromCitiesKm));
  });

  test('the method and the added minutes stay within a country', () {
    final old = PrayerSettings.forCity(city('Cairo')).copyWith(
      method: PrayerMethod.ummAlQura,
      hanafi: true,
      adjustments: {PrayerTime.fajr: 3},
    );
    final tanta = placeFor(const LocationFix(30.79, 31), list, now);
    final home = relocate(old, tanta);
    expect(home.city, same(tanta));
    expect(home.method, PrayerMethod.ummAlQura);
    expect(home.hanafi, isTrue);
    expect(home.adjustments, {PrayerTime.fajr: 3});

    final abroad = relocate(
      old,
      placeFor(const LocationFix(51.5, -0.12), list, now),
    );
    expect(abroad.method, PrayerMethod.muslimWorldLeague);
    expect(abroad.adjustments, isEmpty);
    expect(abroad.hanafi, isTrue);
    expect(relocate(null, tanta).method, PrayerMethod.egyptian);
  });

  test('an automatic location is stale after six hours', () {
    final place = placeFor(const LocationFix(30.79, 31), list, now);
    bool stale(Duration after) => isStale(place, now.add(after));
    expect(stale(const Duration(hours: 5, minutes: 59)), isFalse);
    expect(stale(const Duration(hours: 6)), isTrue);
    // A clock turned back does not freeze it.
    expect(stale(const Duration(days: -1)), isTrue);
    expect(isStale(city('Cairo'), now), isFalse);
  });

  test('it moves only beyond three kilometres', () {
    final old = placeFor(const LocationFix(30.79, 31), list, now);
    final later = now.add(const Duration(hours: 7));
    final near = refreshed(
      old,
      placeFor(const LocationFix(30.81, 31), list, later),
    );
    expect(near.latitude, 30.79);
    expect(near.locatedAt, later);
    final far = refreshed(
      old,
      placeFor(const LocationFix(30.83, 31), list, later),
    );
    expect(far.latitude, 30.83);
  });

  test('a located place survives storage', () {
    final settings = PrayerSettings.forCity(
      placeFor(const LocationFix(30.79, 31, altitude: 12), list, now),
    );
    final copy = PrayerSettings.fromJson(settings.toJson())!;
    expect(copy.toJson().toString(), settings.toJson().toString());
    expect(copy.city.locatedAt, now);
    expect(copy.city.altitude, 12);
    // A city chosen by hand is stored as it always was.
    expect(city('Cairo').toJson().keys, [
      'name',
      'nameAr',
      'country',
      'latitude',
      'longitude',
      'timeZone',
    ]);
  });

  test('the governorates come first, all twenty seven of them', () {
    expect(list.capitals, hasLength(27));
    expect(list.capitals.first.$1.ar, 'القاهرة');
    expect(list.capitals[1].$1.ar, 'الجيزة');
    expect(list.capitals[2].$1.ar, 'الإسكندرية');
    expect(list.capitals.last.$1.ar, 'مطروح');
    expect({for (final (_, c) in list.capitals) c.country}, {'EGY'});
    expect(list.search('').take(27), [for (final (_, c) in list.capitals) c]);
    expect(list.search('').length, list.cities.length);
  });

  test('a governorate is found by its name, and Egypt comes first', () {
    String first(String query) => list.search(query).first.name;
    expect(first('الدقهلية'), 'El Mansura');
    expect(first('دقهليه'), 'El Mansura');
    expect(first('gharbia'), 'Tanta');
    expect(first('البحر الأحمر'), 'Hurghada');
    expect(first('شمال سيناء'), 'El Arish');
    // Also the name of a place abroad, which comes after.
    expect(list.search('الإسكندرية').first.country, 'EGY');
  });
}
