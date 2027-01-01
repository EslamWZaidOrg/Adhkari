import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/quran_providers.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/khatma/khatma_card.dart';
import 'package:adhkari/features/quran/quran_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The compact way back into the Quran on the home screen. Nothing until
/// something was read, and the text is only loaded while a khatma runs.
class QuranHomeCard extends ConsumerWidget {
  const QuranHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // While a khatma runs, its part of today takes this place.
    if (homeKhatma(ref) case final khatma?) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(top: 16),
        child: KhatmaCard(khatma, leadsToKhatma: true),
      );
    }
    final place = ref.watch(quranPlaceProvider).value;
    if (place == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final settings = ref.watch(settingsProvider);
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 16),
      child: AppCard(
        onTap: () => context.push(AppRoutes.quranRead(place.ref)),
        child: Row(
          children: [
            const IconTile(AppIcons.quran),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.quranContinueReading, style: theme.titleSmall),
                  Text(
                    l10n.placeOf(
                      settings,
                      place.surahName,
                      place.latinName,
                      place.ref.ayah,
                    ),
                    style: theme.bodySmall,
                  ),
                ],
              ),
            ),
            Icon(
              AppIcons.next,
              size: AppIconSize.inline,
              color: context.colors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
