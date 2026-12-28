import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/theme.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class AdhkariApp extends ConsumerWidget {
  const AdhkariApp({super.key});

  // Fixed until phase 3 derives it from the time of day.
  static const _dayLight = DayLight.day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildAppTheme(Brightness.light, _dayLight),
      darkTheme: buildAppTheme(Brightness.dark, _dayLight),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
