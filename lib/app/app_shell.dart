import 'package:adhkari/app/bottom_dock.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/widgets/glyphs.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Hosts the bottom tabs and keeps each tab's state alive.
///
/// The body runs under the floating dock. Its `MediaQuery.paddingOf` tells each
/// screen how much room to leave at the end of what it scrolls.
class AppShell extends ConsumerWidget {
  const AppShell({required this.shell, super.key});

  static const _memorizeBranch = 2;

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final seniorMode = ref.watch(settingsProvider.select((s) => s.seniorMode));
    final haptics = ref.watch(settingsProvider.select((s) => s.haptics));
    // Senior mode leaves out the memorization tab.
    final branches = [
      for (var i = 0; i < 4; i++)
        if (!seniorMode || i != _memorizeBranch) i,
    ];
    final selected = branches.indexOf(shell.currentIndex);
    final tabs = [
      DockTab(
        label: l10n.tabHome,
        icon: const Icon(AppIcons.home),
        selectedIcon: const Icon(AppIcons.homeFill),
      ),
      DockTab(
        label: l10n.tabLibrary,
        icon: const Icon(AppIcons.library),
        selectedIcon: const Icon(AppIcons.libraryFill),
      ),
      DockTab(
        label: l10n.tabMemorize,
        icon: const Icon(AppIcons.memorize),
        selectedIcon: const Icon(AppIcons.memorizeFill),
      ),
      DockTab(
        label: l10n.tabTasbih,
        icon: const TasbihGlyph(),
        selectedIcon: const TasbihGlyph(filled: true),
      ),
    ];
    return Scaffold(
      extendBody: true,
      body: shell,
      bottomNavigationBar: BottomDock(
        tabs: [for (final i in branches) tabs[i]],
        selectedIndex: selected < 0 ? 0 : selected,
        haptics: haptics,
        onSelected: (index) => shell.goBranch(
          branches[index],
          initialLocation: branches[index] == shell.currentIndex,
        ),
      ),
    );
  }
}
