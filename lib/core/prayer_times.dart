/// Prayer times worked out on the device from the chosen city.
library;

import 'dart:convert';

import 'package:adhan_dart/adhan_dart.dart' as adhan;
import 'package:adhkari/core/arabic_text.dart';
import 'package:adhkari/core/governorates.dart';

/// The times shown in the app. The names are stored in the settings.
enum PrayerTime { fajr, sunrise, dhuhr, asr, maghrib, isha }

/// Calculation methods of the adhan_dart package. The angles come from there.
/// The names are stored in the settings.
enum PrayerMethod {
  egyptian,
  ummAlQura,
  muslimWorldLeague,
  gulfRegion,
  dubai,
  kuwait,
  qatar,
  jordan,
  tunisia,
  algerian,
  morocco,
  turkiye,
  karachi,
  indonesian,
  singapore,
  northAmerica,
  moonsightingCommittee,
  france,
  portugal,
  russia,
  tehran,
  jafari;

  /// The method of the country's own authority, where the package has one.
  static PrayerMethod forCountry(String code) => switch (code) {
    'EGY' || 'SDN' || 'LBY' || 'SYR' || 'LBN' || 'PSX' => egyptian,
    'SAU' || 'YEM' => ummAlQura,
    'ARE' => dubai,
    'OMN' || 'BHR' => gulfRegion,
    'KWT' => kuwait,
    'QAT' => qatar,
    'JOR' => jordan,
    'TUN' => tunisia,
    'DZA' => algerian,
    'MAR' || 'SAH' => morocco,
    'TUR' || 'CYN' => turkiye,
    'PAK' || 'IND' || 'BGD' || 'AFG' => karachi,
    'IDN' => indonesian,
    'SGP' || 'MYS' || 'BRN' => singapore,
    'USA' || 'CAN' => northAmerica,
    'FRA' => france,
    'PRT' => portugal,
    'RUS' => russia,
    'IRN' => tehran,
    _ => muslimWorldLeague,
  };

  adhan.CalculationParameters get _parameters => switch (this) {
    egyptian => adhan.CalculationMethodParameters.egyptian(),
    ummAlQura => adhan.CalculationMethodParameters.ummAlQura(),
    muslimWorldLeague => adhan.CalculationMethodParameters.muslimWorldLeague(),
    gulfRegion => adhan.CalculationMethodParameters.gulfRegion(),
    dubai => adhan.CalculationMethodParameters.dubai(),
    kuwait => adhan.CalculationMethodParameters.kuwait(),
    qatar => adhan.CalculationMethodParameters.qatar(),
    jordan => adhan.CalculationMethodParameters.jordan(),
    tunisia => adhan.CalculationMethodParameters.tunisia(),
    algerian => adhan.CalculationMethodParameters.algerian(),
    morocco => adhan.CalculationMethodParameters.morocco(),
    turkiye => adhan.CalculationMethodParameters.turkiye(),
    karachi => adhan.CalculationMethodParameters.karachi(),
    indonesian => adhan.CalculationMethodParameters.indonesian(),
    singapore => adhan.CalculationMethodParameters.singapore(),
    northAmerica => adhan.CalculationMethodParameters.northAmerica(),
    moonsightingCommittee =>
      adhan.CalculationMethodParameters.moonsightingCommittee(),
    france => adhan.CalculationMethodParameters.france(),
    portugal => adhan.CalculationMethodParameters.portugal(),
    russia => adhan.CalculationMethodParameters.russia(),
    tehran => adhan.CalculationMethodParameters.tehran(),
    jafari => adhan.CalculationMethodParameters.jafari(),
  };
}

class City {
  const City({
    required this.name,
    required this.nameAr,
    required this.country,
    required this.latitude,
    required this.longitude,
    this.timeZone = '',
    this.locatedAt,
    this.nearKm = 0,
    this.altitude,
  });

  static City? fromJson(Object? json) => switch (json) {
    {
      'name': final String name,
      'nameAr': final String nameAr,
      'country': final String country,
      'latitude': final num latitude,
      'longitude': final num longitude,
      'timeZone': final String timeZone,
    }
        when latitude.abs() <= 90 && longitude.abs() <= 180 =>
      City(
        name: name,
        nameAr: nameAr,
        country: country,
        latitude: latitude.toDouble(),
        longitude: longitude.toDouble(),
        timeZone: timeZone,
        locatedAt: switch ((json as Map)['locatedAt']) {
          final int ms => DateTime.fromMillisecondsSinceEpoch(ms),
          _ => null,
        },
        nearKm: switch (json['nearKm']) {
          final num km => km.toDouble(),
          _ => 0,
        },
        altitude: (json['altitude'] as num?)?.toDouble(),
      ),
    _ => null,
  };

  final String name;
  final String nameAr;

  /// ISO 3166 style code of three letters, or empty.
  final String country;
  final double latitude;
  final double longitude;

  /// IANA name, or empty when the source has none.
  final String timeZone;

  /// When the phone itself said that it is here, or null for a city that was
  /// chosen by hand. With it, [latitude] and [longitude] are where the phone
  /// is and the names are those of the nearest city, [nearKm] away.
  final DateTime? locatedAt;
  final double nearKm;

  /// Metres above the sea, when the phone knows it.
  final double? altitude;

  bool get located => locatedAt != null;

  /// The same place, read again at [time].
  City seenAt(DateTime time) => City(
    name: name,
    nameAr: nameAr,
    country: country,
    latitude: latitude,
    longitude: longitude,
    timeZone: timeZone,
    locatedAt: time,
    nearKm: nearKm,
    altitude: altitude,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'nameAr': nameAr,
    'country': country,
    'latitude': latitude,
    'longitude': longitude,
    'timeZone': timeZone,
    'locatedAt': ?locatedAt?.millisecondsSinceEpoch,
    if (located) 'nearKm': nearKm,
    'altitude': ?altitude,
  };
}

class PrayerSettings {
  const PrayerSettings({
    required this.city,
    required this.method,
    this.hanafi = false,
    this.adjustments = const {},
  });

  factory PrayerSettings.forCity(City city) =>
      PrayerSettings(city: city, method: PrayerMethod.forCountry(city.country));

  static const maxAdjustment = 60;

  static PrayerSettings? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final city = City.fromJson(json['city']);
    if (city == null) return null;
    final minutes = json['adjustments'];
    return PrayerSettings(
      city: city,
      method:
          PrayerMethod.values.asNameMap()[json['method']] ??
          PrayerMethod.forCountry(city.country),
      hanafi: json['hanafi'] == true,
      adjustments: {
        if (minutes is Map<String, dynamic>)
          for (final prayer in PrayerTime.values)
            if (minutes[prayer.name] case final int m
                when m.abs() <= maxAdjustment)
              prayer: m,
      },
    );
  }

  final City city;
  final PrayerMethod method;

  /// Asr when the shadow is twice as long as the object.
  final bool hanafi;

  /// Minutes added by the user to match the timetable of their mosque.
  final Map<PrayerTime, int> adjustments;

  PrayerSettings copyWith({
    City? city,
    PrayerMethod? method,
    bool? hanafi,
    Map<PrayerTime, int>? adjustments,
  }) => PrayerSettings(
    city: city ?? this.city,
    method: method ?? this.method,
    hanafi: hanafi ?? this.hanafi,
    adjustments: adjustments ?? this.adjustments,
  );

  Map<String, dynamic> toJson() => {
    'city': city.toJson(),
    'method': method.name,
    'hanafi': hanafi,
    'adjustments': {
      for (final MapEntry(key: prayer, value: m) in adjustments.entries)
        prayer.name: m,
    },
  };

  /// The times of a calendar day as local [DateTime]s, rounded to the minute.
  Map<PrayerTime, DateTime> timesOn(DateTime date) {
    final coordinates = adhan.Coordinates(city.latitude, city.longitude);
    final times = adhan.PrayerTimes(
      // UTC, so that a clock change in the local zone cannot shift the day.
      date: DateTime.utc(date.year, date.month, date.day),
      coordinates: coordinates,
      calculationParameters: method._parameters.copyWith(
        madhab: hanafi ? adhan.Madhab.hanafi : adhan.Madhab.shafi,
        highLatitudeRule: adhan.HighLatitudeRule.recommended(coordinates),
        polarCircleResolution: adhan.PolarCircleResolution.aqrabBalad,
      ),
    );
    DateTime at(PrayerTime prayer, DateTime time) =>
        time.add(Duration(minutes: adjustments[prayer] ?? 0)).toLocal();
    return {
      PrayerTime.fajr: at(PrayerTime.fajr, times.fajr),
      PrayerTime.sunrise: at(PrayerTime.sunrise, times.sunrise),
      PrayerTime.dhuhr: at(PrayerTime.dhuhr, times.dhuhr),
      PrayerTime.asr: at(PrayerTime.asr, times.asr),
      PrayerTime.maghrib: at(PrayerTime.maghrib, times.maghrib),
      PrayerTime.isha: at(PrayerTime.isha, times.isha),
    };
  }

  /// The first time after [now], today or tomorrow.
  (PrayerTime, DateTime) nextAfter(DateTime now) {
    for (var day = 0; ; day++) {
      final date = DateTime(now.year, now.month, now.day + day);
      for (final MapEntry(key: prayer, value: at) in timesOn(date).entries) {
        // Sunrise is not a prayer.
        if (prayer != PrayerTime.sunrise && at.isAfter(now)) {
          return (prayer, at);
        }
      }
    }
  }
}

/// The bundled list of cities, most populated first.
class CityList {
  CityList._(this._countries, this.cities);

  factory CityList.parse(String tsv) {
    final countries = <String, (String, String)>{};
    final cities = <City>[];
    for (final line in const LineSplitter().convert(tsv)) {
      final cells = line.split('\t');
      if (line.startsWith('#')) {
        countries[cells[0].substring(1)] = (cells[1], cells[2]);
      } else if (cells.length == 6) {
        cities.add(
          City(
            name: cells[0],
            nameAr: cells[1],
            country: cells[2],
            latitude: double.parse(cells[3]),
            longitude: double.parse(cells[4]),
            timeZone: cells[5],
          ),
        );
      }
    }
    return CityList._(countries, cities);
  }

  final Map<String, (String, String)> _countries;
  final List<City> cities;

  String countryName(City city, {required bool english}) {
    final names = _countries[city.country];
    if (names == null) return '';
    return english ? names.$1 : names.$2;
  }

  /// The capitals of the governorates of Egypt, in the usual order.
  late final List<(Governorate, City)> capitals = [
    for (final governorate in governorates)
      for (final city in cities)
        if (city.country == egyptCode && city.name == governorate.capital)
          (governorate, city),
  ];

  late final Map<City, Governorate> _governorateOf = {
    for (final (governorate, city) in capitals) city: governorate,
  };

  /// The governorate that [city] of this list is the capital of, or null.
  Governorate? governorateOf(City city) => _governorateOf[city];

  /// The cities of Egypt that are not capitals of a governorate.
  late final List<City> otherEgyptian = [
    for (final c in cities)
      if (c.country == egyptCode && !_governorateOf.containsKey(c)) c,
  ];

  /// Every city that is not in Egypt, most populated first.
  late final List<City> abroad = [
    for (final c in cities)
      if (c.country != egyptCode) c,
  ];

  // Egypt first: its governorates, its other cities, then the rest.
  late final List<(String, City)> _index = [
    for (final c in [
      for (final (_, city) in capitals) city,
      ...otherEgyptian,
      ...abroad,
    ])
      (
        [
          c.nameAr,
          c.name,
          countryName(c, english: false),
          countryName(c, english: true),
          if (_governorateOf[c] case final governorate?) ...[
            governorate.ar,
            governorate.en,
          ],
        ].map((name) => ' ${normalizeForSearch(name)}').join('\n'),
        c,
      ),
  ];

  /// Cities whose name, governorate or country has a word starting with
  /// [query], those of Egypt first.
  List<City> search(String query) {
    final wanted = normalizeForSearch(query);
    if (wanted.isEmpty) return [for (final (_, city) in _index) city];
    // Names often start with "al-", which people leave out.
    final starts = [' $wanted', ' ال$wanted'];
    return [
      for (final (names, city) in _index)
        if (starts.any(names.contains)) city,
    ];
  }
}
