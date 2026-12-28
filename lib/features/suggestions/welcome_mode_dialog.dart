import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/suggestions/suggestion_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Chooses how often the welcome card appears.
Future<void> showWelcomeModeDialog(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) => Consumer(
    builder: (context, ref, _) {
      final l10n = AppLocalizations.of(context);
      final current = ref.watch(settingsProvider.select((s) => s.welcome));
      return SimpleDialog(
        title: Text(l10n.welcomeSetting),
        children: [
          for (final mode in WelcomeMode.values)
            Semantics(
              inMutuallyExclusiveGroup: true,
              checked: mode == current,
              child: SimpleDialogOption(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 14,
                ),
                onPressed: () {
                  ref
                      .read(settingsProvider.notifier)
                      .change((s) => s.copyWith(welcome: mode));
                  Navigator.of(context).pop();
                },
                child: Row(
                  children: [
                    Icon(
                      mode == current
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: context.colors.gold,
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(l10n.welcomeModeName(mode))),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  ),
);
