import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Writes assets/cities.tsv from the public domain Natural Earth tables.
///
/// Usage: dart run tool/build_cities.dart PLACES.dbf COUNTRIES.dbf
/// The downloads are listed in docs/SOURCES.md. They are large, so only the
/// result is kept in the repository.
void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln('Usage: build_cities.dart <places.dbf> <countries.dbf>');
    exit(64);
  }
  final places = readDbf(File(args[0]).readAsBytesSync(), const {
    'NAME', 'NAME_AR', 'ADM0_A3', 'ADM0NAME', 'LATITUDE', 'LONGITUDE', //
    'TIMEZONE', 'POP_MAX', 'FEATURECLA',
  });
  final countries = {
    for (final c in readDbf(File(args[1]).readAsBytesSync(), const {
      'ADM0_A3', 'NAME_EN', 'NAME_AR', //
    }))
      c['ADM0_A3']!: (c['NAME_EN']!, c['NAME_AR']!),
    ..._missingCountries,
  };
  final cities =
      places
          .where(
            (p) => !const {
              'Scientific station',
              'Meteorological Station',
              'Historic place',
            }.contains(p['FEATURECLA']),
          )
          .toList()
        ..sort((a, b) => _population(b).compareTo(_population(a)));

  final out = StringBuffer();
  for (final code in {for (final c in cities) c['ADM0_A3']!}.toList()..sort()) {
    final names = countries[code];
    if (names == null) throw StateError('No country name for $code');
    out.writeln('#$code\t${names.$1}\t${names.$2}');
  }
  for (final c in cities) {
    final name = c['NAME']!;
    final code = c['ADM0_A3']!;
    out.writeln(
      [
        name,
        _arabicFixes[(name, code)] ?? _withoutPrefix(c['NAME_AR']!),
        // Its status is disputed, so the list names no country for it.
        if (name == 'Jerusalem') '' else code,
        double.parse(c['LATITUDE']!).toStringAsFixed(4),
        double.parse(c['LONGITUDE']!).toStringAsFixed(4),
        c['TIMEZONE'],
      ].join('\t'),
    );
  }
  File('assets/cities.tsv').writeAsStringSync(out.toString());
  stdout.writeln('Wrote ${cities.length} cities.');
}

int _population(Map<String, String> place) =>
    double.parse(place['POP_MAX']!).round();

/// "محافظة القطيف" is the name of the governorate around the city.
String _withoutPrefix(String name) =>
    name.replaceFirst(RegExp('^(محافظة|ولاية) '), '');

/// Wrong or unusual Arabic names in the source.
const _arabicFixes = {
  ('El Mansura', 'EGY'): 'المنصورة',
  ('Giza', 'EGY'): 'الجيزة',
  ('El Kharga', 'EGY'): 'الخارجة',
  ('Dawmat al Jandal', 'SAU'): 'دومة الجندل',
  ('Alayat Samail', 'OMN'): 'سمائل',
  ('Dongola', 'SDN'): 'دنقلا',
  ('Ad Dakhla', 'MAR'): 'الداخلة',
};

/// Not in the countries table.
const _missingCountries = {
  'GIB': ('Gibraltar', 'جبل طارق'),
  'SJM': ('Svalbard', 'سفالبارد'),
  'SSD': ('South Sudan', 'جنوب السودان'),
  'TKL': ('Tokelau', 'توكيلاو'),
};

/// Reads the wanted text columns of a dBASE table in UTF-8.
List<Map<String, String>> readDbf(Uint8List bytes, Set<String> wanted) {
  final data = ByteData.sublistView(bytes);
  final count = data.getUint32(4, Endian.little);
  final headerSize = data.getUint16(8, Endian.little);
  final recordSize = data.getUint16(10, Endian.little);
  final fields = <(String, int, int)>[];
  var position = 1;
  for (var at = 32; bytes[at] != 0x0D; at += 32) {
    final name = ascii.decode(
      bytes.sublist(at, at + 11).takeWhile((b) => b != 0).toList(),
    );
    final size = bytes[at + 16];
    if (wanted.contains(name)) fields.add((name, position, size));
    position += size;
  }
  if (fields.length != wanted.length) throw StateError('Missing columns');
  return [
    for (var i = 0; i < count; i++)
      {
        for (final (name, from, size) in fields)
          name: utf8
              .decode(
                Uint8List.sublistView(
                  bytes,
                  headerSize + i * recordSize + from,
                  headerSize + i * recordSize + from + size,
                ),
              )
              .replaceAll('\u0000', '')
              .trim(),
      },
  ];
}
