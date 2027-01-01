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

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final haptics = ref.watch(settingsProvider.select((s) => s.haptics));
    final tabs = [
      DockTab(
        label: l10n.tabHome,
        icon: const Icon(AppIcons.home),
        selectedIcon: const Icon(AppIcons.homeFill),
      ),
      DockTab(
        label: l10n.tabQuran,
        icon: const Icon(AppIcons.quran),
        selectedIcon: const Icon(AppIcons.quranFill),
      ),
      DockTab(
        label: l10n.tabLibrary,
        icon: const Icon(AppIcons.library),
        selectedIcon: const Icon(AppIcons.libraryFill),
      ),
      DockTab(
        label: l10n.tabPrayer,
        icon: const Icon(AppIcons.prayerTab),
        selectedIcon: const Icon(AppIcons.prayerTabFill),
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
        tabs: tabs,
        selectedIndex: shell.currentIndex,
        haptics: haptics,
        onSelected: (index) =>
            shell.goBranch(index, initialLocation: index == shell.currentIndex),
      ),
    );
  }
}
