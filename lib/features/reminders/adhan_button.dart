import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Straight to the settings of the adhan. Its bell shows whether it is on.
class AdhanButton extends ConsumerWidget {
  const AdhanButton({this.labelled = false, super.key});

  /// With its word, at the top of a screen.
  final bool labelled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final on = ref.watch(
      settingsProvider.select(
        (s) => !s.muted && s.prayer != null && s.prayerAlerts.adhanOn,
      ),
    );
    final tooltip = on ? l10n.adhanButtonOn : l10n.adhanButtonOff;
    void open() => context.push(AppRoutes.adhan);
    if (labelled && !hasLargeText(context)) {
      return TopAction(
        icon: on ? AppIcons.bellActive : AppIcons.bellOff,
        label: l10n.qbAdhan,
        tooltip: tooltip,
        color: on ? null : context.colors.textSecondary,
        onPressed: open,
      );
    }
    return IconButton.filledTonal(
      tooltip: tooltip,
      color: on ? context.colors.gold : context.colors.textSecondary,
      icon: Icon(on ? AppIcons.bellActive : AppIcons.bellOff),
      onPressed: open,
    );
  }
}
