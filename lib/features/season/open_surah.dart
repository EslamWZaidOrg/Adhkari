import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Opens a surah in the reader of the Quran. Null while there is no reader, and
/// then nothing offers to open one.
final openSurahProvider = Provider<void Function(BuildContext, int surah)?>(
  (ref) => null,
);
