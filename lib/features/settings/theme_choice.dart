import 'package:adhkari/app/icons.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/settings/choice_bar.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Light, dark or as the phone. The app changes at once.
class ThemeChoice extends ConsumerWidget {
  const ThemeChoice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ChoiceBar<ThemeMode>(
      choices: [
        (value: ThemeMode.light, label: l10n.themeLight, icon: AppIcons.sun),
        (value: ThemeMode.dark, label: l10n.themeDark, icon: AppIcons.moon),
        (
          value: ThemeMode.system,
          label: l10n.themeSystem,
          icon: AppIcons.themeAuto,
        ),
      ],
      selected: ref.watch(settingsProvider.select((s) => s.themeMode)),
      onSelected: (mode) => ref
          .read(settingsProvider.notifier)
          .change((s) => s.copyWith(themeMode: mode))
          .ignore(),
    );
  }
}
