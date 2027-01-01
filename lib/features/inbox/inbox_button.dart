import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/features/inbox/inbox_providers.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The way to the notifications that passed, in the header of the home screen,
/// with a dot while one was not seen.
class InboxButton extends ConsumerWidget {
  const InboxButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final unread = ref.watch(
      inboxLinesProvider.select((lines) => lines.any((l) => l.unread)),
    );
    return IconButton.filledTonal(
      onPressed: () => context.push(AppRoutes.inbox),
      tooltip: unread ? l10n.inboxNew : l10n.inboxTitle,
      icon: Badge(
        isLabelVisible: unread,
        smallSize: 10,
        backgroundColor: context.colors.goldBright,
        child: const Icon(AppIcons.inbox),
      ),
    );
  }
}
