import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The other program of the owner of the app: reading and memorizing the Quran.
const tilawaUrl = 'https://quran-tilawa-xi.vercel.app/';

/// Leads to [tilawaUrl] in the browser. Nothing is loaded from it here: the
/// picture is part of the app.
class TilawaCard extends ConsumerWidget {
  const TilawaCard({super.key});

  /// The size of the picture, so that its room is known before it is read.
  static const _aspect = 412 / 200;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final messenger = ScaffoldMessenger.of(context);

    Future<void> attempt(Future<bool> Function(PlatformBridge) action) async {
      if (await action(ref.read(platformProvider))) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.tilawaFailed)));
    }

    void open() => attempt((p) => p.openLink(tilawaUrl)).ignore();

    return AppCard(
      padding: EdgeInsetsDirectional.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.large),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The button under it does the same for a screen reader.
            ExcludeSemantics(
              child: GestureDetector(
                onTap: open,
                child: AspectRatio(
                  aspectRatio: _aspect,
                  child: Image.asset(
                    'assets/images/tilawa.webp',
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(l10n.tilawaTitle, style: theme.titleLarge),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.tilawaBody,
                    style: theme.bodyMedium?.copyWith(
                      color: context.colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: open,
                    child: Text(l10n.tilawaOpen, textAlign: TextAlign.center),
                  ),
                  const SizedBox(height: 4),
                  TextButton.icon(
                    onPressed: () => attempt(
                      (p) => p.shareText('${l10n.tilawaTitle}\n$tilawaUrl'),
                    ).ignore(),
                    icon: const Icon(AppIcons.share, size: AppIconSize.inline),
                    label: Text(l10n.tilawaSend, textAlign: TextAlign.center),
                  ),
                  Text(
                    l10n.tilawaNote,
                    textAlign: TextAlign.center,
                    style: theme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
