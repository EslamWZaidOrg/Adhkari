import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Temporary body for sections that a later phase will build.
class PlaceholderBody extends StatelessWidget {
  const PlaceholderBody({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(AppSpacing.screenMargin),
        child: Text(
          AppLocalizations.of(context).sectionUnderConstruction,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
