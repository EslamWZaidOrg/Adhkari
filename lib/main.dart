import 'package:adhkari/app/adhkari_app.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  LicenseRegistry.addLicense(_fontLicenses);
  runApp(const ProviderScope(child: AdhkariApp()));
}

Stream<LicenseEntry> _fontLicenses() async* {
  const fonts = {
    'Amiri': 'assets/fonts/OFL-amiri.txt',
    'Amiri Quran': 'assets/fonts/OFL-amiriquran.txt',
    'IBM Plex Sans Arabic': 'assets/fonts/OFL-ibmplexsansarabic.txt',
  };
  for (final MapEntry(key: name, value: path) in fonts.entries) {
    yield LicenseEntryWithLineBreaks([name], await rootBundle.loadString(path));
  }
}
