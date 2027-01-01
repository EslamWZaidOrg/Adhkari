import 'package:adhkari/app/tokens.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One tab of the [BottomDock].
class DockTab {
  const DockTab({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;

  /// Outlined.
  final Widget icon;

  /// Filled.
  final Widget selectedIcon;
}

/// The bottom tabs as a floating, rounded bar with a gold halo that slides to
/// the selected one. The screen scrolls under it and fades out around it.
///
/// A [NavigationBar] does the work of the tabs, so that a screen reader says
/// which one is selected and "tab 1 of 5".
class BottomDock extends StatelessWidget {
  const BottomDock({
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
    this.haptics = true,
    super.key,
  });

  static const double height = 68;
  static const double radius = 28;

  /// Room between the halo and the edges of the dock.
  static const double haloInset = 6;

  final List<DockTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final bool haptics;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final light = Theme.of(context).brightness == Brightness.light;
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final side = narrow ? 8.0 : 16.0;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppMotion.slow;
    // A large text needs a taller bar, not a wider one: the labels stop growing
    // earlier on a narrow screen, so that each stays on one line.
    final maxScale = narrow ? 1.15 : 1.3;
    final scale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
      1.0,
      maxScale,
    );
    final barHeight = height + (scale - 1) * 24;

    final bar = Stack(
      children: [
        Positioned.fill(
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final slot = constraints.maxWidth / tabs.length;
                return Stack(
                  children: [
                    AnimatedPositionedDirectional(
                      key: const ValueKey('dock-halo'),
                      duration: duration,
                      curve: AppMotion.curve,
                      start: slot * selectedIndex + haloInset,
                      width: slot - haloInset * 2,
                      top: haloInset,
                      bottom: haloInset,
                      child: const _Halo(),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        MediaQuery.removePadding(
          context: context,
          removeLeft: true,
          removeRight: true,
          removeBottom: true,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: maxScale,
            child: NavigationBar(
              height: barHeight,
              backgroundColor: const Color(0x00000000),
              // The halo behind is the indicator.
              indicatorColor: const Color(0x00000000),
              overlayColor: const WidgetStatePropertyAll(Color(0x00000000)),
              labelPadding: const EdgeInsetsDirectional.only(top: 2),
              animationDuration: duration,
              selectedIndex: selectedIndex,
              onDestinationSelected: (index) {
                if (haptics && index != selectedIndex) {
                  HapticFeedback.selectionClick().ignore();
                }
                onSelected(index);
              },
              destinations: [
                for (final tab in tabs)
                  NavigationDestination(
                    icon: tab.icon,
                    selectedIcon: tab.selectedIcon,
                    label: tab.label,
                    // The label is always there to read.
                    tooltip: '',
                  ),
              ],
            ),
          ),
        ),
      ],
    );

    return Stack(
      fit: StackFit.passthrough,
      children: [
        // What scrolls past fades into the background, so that no text ever
        // runs into the dock. It lets taps through.
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, 0.4, 1],
                  colors: [
                    colors.background.withValues(alpha: 0),
                    colors.background.withValues(alpha: 0.86),
                    colors.background,
                  ],
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(side, 20, side, 10),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                // On a tablet the dock stays a dock.
                constraints: const BoxConstraints(maxWidth: 520),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.elevated,
                    borderRadius: BorderRadius.circular(radius),
                    boxShadow: [
                      BoxShadow(
                        color: light
                            ? const Color(0x2E5C4016)
                            : const Color(0x8C000000),
                        blurRadius: 28,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  position: DecorationPosition.background,
                  child: DecoratedBox(
                    // Over the content, so that the hairline is never hidden.
                    position: DecorationPosition.foreground,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(radius),
                      border: Border.all(
                        color: light
                            ? colors.border
                            : Color.alphaBlend(
                                colors.gold.withValues(alpha: 0.18),
                                colors.border,
                              ),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(radius),
                      child: Material(
                        type: MaterialType.transparency,
                        child: bar,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The gold pill behind the selected tab.
class _Halo extends StatelessWidget {
  const _Halo();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final light = Theme.of(context).brightness == Brightness.light;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            colors.goldBright.withValues(alpha: light ? 0.16 : 0.22),
            colors.goldBright.withValues(alpha: light ? 0.07 : 0.08),
          ],
        ),
        border: Border.all(color: colors.gold.withValues(alpha: 0.35)),
        borderRadius: BorderRadius.circular(
          BottomDock.radius - BottomDock.haloInset,
        ),
      ),
    );
  }
}
