import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/library_api.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/online_library/library_state.dart';
import 'package:adhkari/features/online_library/library_widgets.dart';
import 'package:adhkari/features/remote/remote_app.dart';
import 'package:adhkari/features/remote/remote_state.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// "The library" on the home screen: the newest side by side. Nothing at all
/// while there is no library, or nothing to show in it.
class LibraryHomeSection extends ConsumerStatefulWidget {
  const LibraryHomeSection({super.key});

  /// How many the row shows.
  static const count = 10;

  @override
  ConsumerState<LibraryHomeSection> createState() => _LibraryHomeSectionState();
}

class _LibraryHomeSectionState extends ConsumerState<LibraryHomeSection> {
  late final AppLifecycleListener _lifecycle;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _check);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // False while another tab is on the screen.
    final shown = TickerMode.valuesOf(context).enabled;
    final appeared = shown && !_shown;
    _shown = shown;
    if (appeared) _check();
  }

  /// After the frame, so that the home screen never waits for it.
  void _check() {
    if (ref.read(libraryBaseProvider) == null) return;
    if (!ref.read(remoteSwitchProvider(RemoteFeature.library)).on) return;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted || !_shown) return;
        unawaited(ref.read(libraryHomeProvider.notifier).check());
      })
      ..ensureVisualUpdate();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(libraryBaseProvider) == null ||
        !ref.watch(remoteSwitchProvider(RemoteFeature.library)).on) {
      return const SizedBox.shrink();
    }
    final home = ref.watch(libraryHomeProvider);
    if (home.items.isEmpty && !home.loading) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final height = hasLargeText(context) ? 200.0 : 148.0;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            l10n.olibTitle,
            trailing: home.items.isEmpty
                ? null
                : TextButton(
                    onPressed: () => context.push(AppRoutes.onlineLibrary),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, AppSpacing.minTouchTarget),
                    ),
                    child: Text(l10n.olibSeeAll),
                  ),
          ),
          const SizedBox(height: 4),
          if (home.items.isEmpty)
            _Placeholder(height, label: l10n.olibLoading)
          else
            SingleChildScrollView(
              key: const ValueKey('libraryRow'),
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, item)
                      in home.items.take(LibraryHomeSection.count).indexed) ...[
                    if (i > 0) const SizedBox(width: 12),
                    _Tile(item, height),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A picture in its own shape with its title under it. An article without a
/// cover is a page with its title on it.
class _Tile extends StatelessWidget {
  const _Tile(this.item, this.height);

  final LibraryItem item;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final image = item.preview;
    final width = image == null
        ? height * 0.8
        : (height * image.aspect).clamp(height * 0.56, height * 1.5);
    final radius = BorderRadius.circular(AppRadius.medium);
    return SizedBox(
      width: width,
      child: Semantics(
        container: true,
        button: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: () => openLibraryItem(context, item),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: height,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: radius,
                  ),
                  foregroundDecoration: BoxDecoration(
                    border: Border.all(color: colors.border),
                    borderRadius: radius,
                  ),
                  child: image != null
                      ? LibraryPicture(image)
                      : Center(
                          child: Icon(
                            AppIcons.text,
                            size: AppIconSize.feature,
                            color: colors.gold,
                          ),
                        ),
                ),
                const SizedBox(height: 6),
                ServerText(item.title, style: theme.labelLarge, maxLines: 2),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Three still tiles while the first answer is on its way.
class _Placeholder extends StatelessWidget {
  const _Placeholder(this.height, {required this.label});

  final double height;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      child: Row(
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Container(
              width: height * 0.7,
              height: height,
              decoration: BoxDecoration(
                color: context.colors.backgroundAlt,
                borderRadius: BorderRadius.circular(AppRadius.medium),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
