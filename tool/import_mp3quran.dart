// Packs the readings of Hafs from Asim of mp3quran.net into the small list the
// app carries (content/raw/mp3quran/readings.json). No audio.
//
// Download the three answers into a folder, then run with that folder:
//   reciters_ar.json   https://www.mp3quran.net/api/v3/reciters?language=ar
//   reciters_eng.json  https://www.mp3quran.net/api/v3/reciters?language=eng
//   reads.json         https://www.mp3quran.net/api/v3/ayat_timing/reads
//
//   dart run tool/import_mp3quran.dart <folder> <date fetched>
import 'dart:convert';
import 'dart:io';

/// The number the data gives Hafs from Asim.
const _hafs = 1;
const _prefixes = ['حفص عن عاصم - ', "Rewayat Hafs A'n Assem - "];

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln('usage: import_mp3quran.dart <folder> <date>');
    exit(64);
  }
  Object read(String name) =>
      jsonDecode(File('${args[0]}/$name').readAsStringSync()) as Object;
  List<dynamic> reciters(String name) =>
      (read(name) as Map<String, dynamic>)['reciters'] as List;

  String style(String name) {
    for (final prefix in _prefixes) {
      if (name.startsWith(prefix)) return name.substring(prefix.length).trim();
    }
    return name.trim();
  }

  final english = <int, (String, String)>{
    for (final r in reciters('reciters_eng.json'))
      for (final m in r['moshaf'] as List)
        m['id'] as int: (r['name'] as String, m['name'] as String),
  };
  // A reading is timed when its timings belong to the same folder of files.
  final timed = <String, int>{
    for (final r in read('reads.json') as List)
      r['folder_url'] as String: r['id'] as int,
  };

  final readings = <Map<String, Object>>[];
  for (final r in reciters('reciters_ar.json')) {
    for (final m in r['moshaf'] as List) {
      final name = m['name'] as String;
      if (m['rewaya_id'] != _hafs || !name.startsWith('حفص عن عاصم')) continue;
      final id = m['id'] as int;
      final server = m['server'] as String;
      final surahs = [
        for (final n in (m['surah_list'] as String).split(',')) int.parse(n),
      ]..sort();
      final en = english[id];
      readings.add({
        'id': id,
        'reciter': r['id'] as int,
        'ar': (r['name'] as String).trim(),
        'en': (en?.$1 ?? r['name'] as String).trim(),
        'styleAr': style(name),
        'styleEn': style(en?.$2 ?? name),
        'server': server,
        // The id the timings are asked with, when the reading has them.
        'read': ?timed[server],
        // Left out for a complete reading.
        if (surahs.length != 114) 'surahs': surahs,
      });
    }
  }
  final out = File('content/raw/mp3quran/readings.json');
  out.writeAsStringSync(
    '{"source":"https://www.mp3quran.net/api/v3","fetched":"${args[1]}",'
    '"readings":[\n${readings.map(jsonEncode).join(',\n')}\n]}\n',
  );
  stdout.writeln(
    '${readings.length} readings, '
    '${readings.where((r) => r.containsKey('read')).length} with timings, '
    '${out.lengthSync()} bytes',
  );
}
