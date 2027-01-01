import 'package:adhkari/app/router.dart';
import 'package:adhkari/core/quran.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Opens a surah in the reader of the Quran. With null, as a test may give it,
/// nothing offers to open one.
final openSurahProvider = Provider<void Function(BuildContext, int surah)?>(
  (ref) =>
      (context, surah) => context.push(AppRoutes.quranRead(VerseRef(surah, 1))),
);
