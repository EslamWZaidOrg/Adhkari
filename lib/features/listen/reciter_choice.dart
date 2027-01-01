/// The chosen reciter, told apart at a glance wherever a reciter is shown: a
/// gold edge, a tinted ground and a gold ring around the picture.
library;

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/recitation.dart';
import 'package:adhkari/features/listen/reciter_avatar.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The ground of what is chosen.
Color chosenTint(AppColors colors) => colors.gold.withValues(alpha: 0.12);

class ChosenReciterCard extends StatelessWidget {
  const ChosenReciterCard(
    this.reading, {
    required this.language,
    this.pictureSize = 56,
    this.details = const [],
    this.onTap,
    super.key,
  });

  final Reading reading;
  final String language;
  final double pictureSize;

  /// Said after the style.
  final List<String> details;

  /// Opens the list of reciters, where this is not it.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final radius = BorderRadius.circular(AppRadius.large);
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppMotion.slow,
      child: Semantics(
        key: ValueKey(reading.id),
        container: true,
        button: onTap != null,
        child: Material(
          color: chosenTint(colors),
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: colors.gold, width: 1.5),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsetsDirectional.all(AppSpacing.card),
              child: Row(
                children: [
                  ReciterAvatar(
                    reciter: reading.reciter,
                    name: reading.name(language),
                    size: pictureSize,
                    chosen: true,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.qbYourReciter,
                          style: theme.labelMedium?.copyWith(
                            color: colors.gold,
                          ),
                        ),
                        Text(reading.name(language), style: theme.titleMedium),
                        Text(
                          [reading.style(language), ...details].join(' · '),
                          style: theme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (onTap != null)
                    Icon(
                      AppIcons.next,
                      size: AppIconSize.inline,
                      color: colors.gold,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
