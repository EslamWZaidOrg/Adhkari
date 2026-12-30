import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/prayer_times.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The chosen city, as the button that changes it.
class CityButton extends StatelessWidget {
  const CityButton(this.city, {super.key});

  final City city;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    return Tooltip(
      message: l10n.changeCity,
      child: TextButton(
        onPressed: () => context.push(AppRoutes.cities),
        style: TextButton.styleFrom(
          foregroundColor: colors.text,
          minimumSize: const Size(48, AppSpacing.minTouchTarget),
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              city.located ? AppIcons.myLocation : AppIcons.city,
              size: AppIconSize.inline,
              color: colors.gold,
            ),
            const SizedBox(width: 6),
            Flexible(
              // Two lines where the phone was read: what it is, and the
              // nearest city.
              child: city.located
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.locHere,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          l10n.locNear(
                            l10n.localeName == 'ar' ? city.nameAr : city.name,
                          ),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    )
                  : Text(
                      l10n.cityName(city),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
            ),
            const SizedBox(width: 6),
            Icon(AppIcons.expand, size: 16, color: colors.textSecondary),
          ],
        ),
      ),
    );
  }
}
