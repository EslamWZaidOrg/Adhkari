import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Hosts the bottom tabs and keeps each tab's state alive.
class AppShell extends ConsumerWidget {
  const AppShell({required this.shell, super.key});

  static const _memorizeBranch = 2;

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final seniorMode = ref.watch(settingsProvider.select((s) => s.seniorMode));
    // Senior mode leaves out the memorization tab.
    final branches = [
      for (var i = 0; i < 4; i++)
        if (!seniorMode || i != _memorizeBranch) i,
    ];
    final selected = branches.indexOf(shell.currentIndex);
    final destinations = [
      NavigationDestination(
        icon: const Icon(Icons.home_outlined),
        label: l10n.tabHome,
      ),
      NavigationDestination(
        icon: const Icon(Icons.library_books_outlined),
        label: l10n.tabLibrary,
      ),
      NavigationDestination(
        icon: const Icon(Icons.psychology_outlined),
        label: l10n.tabMemorize,
      ),
      NavigationDestination(
        icon: const Icon(Icons.radio_button_unchecked),
        label: l10n.tabTasbih,
      ),
    ];
    return Scaffold(
      body: shell,
      // A hairline parts the bar from the screen.
      bottomNavigationBar: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.colors.border)),
        ),
        child: NavigationBar(
          selectedIndex: selected < 0 ? 0 : selected,
          onDestinationSelected: (index) => shell.goBranch(
            branches[index],
            initialLocation: branches[index] == shell.currentIndex,
          ),
          destinations: [for (final i in branches) destinations[i]],
        ),
      ),
    );
  }
}
