import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/app_icon_badge.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/dhikr/dhikr_actions.dart';
import 'package:adhkari/features/dhikr/favorite_button.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/suggestions/suggestion_controller.dart';
import 'package:adhkari/features/suggestions/suggestion_labels.dart';
import 'package:adhkari/features/suggestions/suggestion_text.dart';
import 'package:adhkari/features/suggestions/welcome_mode_dialog.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The current suggestion in a gold frame, over the home screen.
class WelcomeDialog extends ConsumerStatefulWidget {
  const WelcomeDialog({super.key});

  @override
  ConsumerState<WelcomeDialog> createState() => _WelcomeDialogState();
}

class _WelcomeDialogState extends ConsumerState<WelcomeDialog> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _another() async {
    await ref.read(suggestionProvider.notifier).next();
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final dhikr = ref.watch(suggestionProvider).value;
    if (dhikr == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final settings = ref.watch(settingsProvider);
    final senior = settings.seniorMode;
    // With large text the smaller actions scroll, to leave room for the words.
    final scrollingActions = hasLargeText(context);
    final label = l10n.kindName(dhikr);

    final actions = Wrap(
      alignment: senior ? WrapAlignment.center : WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [ShareButton(dhikr), if (!senior) FavoriteButton(dhikr)],
        ),
        if (!senior)
          TextButton.icon(
            onPressed: _another,
            icon: const Icon(AppIcons.refresh, size: AppIconSize.inline),
            label: Text(l10n.anotherOne),
          ),
      ],
    );

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.unit * 2),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Semantics(
              scopesRoute: true,
              namesRoute: true,
              explicitChildNodes: true,
              label: label,
              child: Material(
                color: colors.surface,
                borderRadius: BorderRadius.circular(AppRadius.large),
                clipBehavior: Clip.antiAlias,
                child: CustomPaint(
                  foregroundPainter: _FramePainter(colors),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.unit * 2),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // The sign of the app, where there is room for it.
                        if (!scrollingActions &&
                            MediaQuery.sizeOf(context).height >= 640) ...[
                          const SizedBox(height: AppSpacing.unit / 2),
                          const Center(
                            child: ExcludeSemantics(child: AppMark(size: 52)),
                          ),
                        ],
                        Row(
                          children: [
                            // Keeps the label in the middle.
                            const SizedBox(width: AppSpacing.minTouchTarget),
                            Expanded(
                              child: Semantics(
                                header: true,
                                child: Text(
                                  label,
                                  textAlign: TextAlign.center,
                                  style: theme.titleMedium?.copyWith(
                                    color: colors.gold,
                                  ),
                                ),
                              ),
                            ),
                            if (senior)
                              const SizedBox(width: AppSpacing.minTouchTarget)
                            else
                              IconButton(
                                tooltip: l10n.welcomeSettings,
                                color: colors.textSecondary,
                                onPressed: () =>
                                    unawaited(showWelcomeModeDialog(context)),
                                icon: const Icon(
                                  AppIcons.tune,
                                  size: AppIconSize.inline,
                                ),
                              ),
                          ],
                        ),
                        const GoldDivider(),
                        Flexible(
                          child: Scrollbar(
                            controller: _scroll,
                            thumbVisibility: true,
                            child: SingleChildScrollView(
                              key: ValueKey(dhikr.id),
                              controller: _scroll,
                              padding: const EdgeInsetsDirectional.symmetric(
                                horizontal: AppSpacing.unit * 1.5,
                                vertical: AppSpacing.unit * 2,
                              ),
                              child: Semantics(
                                liveRegion: true,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    SuggestionText(dhikr),
                                    if (scrollingActions) actions,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (!scrollingActions) actions,
                        const SizedBox(height: AppSpacing.unit),
                        FilledButton(
                          autofocus: true,
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(l10n.done),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A fine double line of gold with a small diamond at every corner, like the
/// one of [GoldDivider].
class _FramePainter extends CustomPainter {
  const _FramePainter(this.colors);

  static const _inset = 7.0;
  static const _diamond = 4.5;

  final AppColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    Paint line(double alpha) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = colors.gold.withValues(alpha: alpha);
    final outer = (Offset.zero & size).deflate(_inset);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(outer, const Radius.circular(18)),
        line(0.75),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(outer.deflate(3), const Radius.circular(15)),
        line(0.3),
      );
    // On the curve of the corners.
    const reach = _inset + 5.3;
    for (final corner in [
      const Offset(reach, reach),
      Offset(size.width - reach, reach),
      Offset(reach, size.height - reach),
      Offset(size.width - reach, size.height - reach),
    ]) {
      final diamond = Path()
        ..moveTo(corner.dx, corner.dy - _diamond)
        ..lineTo(corner.dx + _diamond, corner.dy)
        ..lineTo(corner.dx, corner.dy + _diamond)
        ..lineTo(corner.dx - _diamond, corner.dy)
        ..close();
      canvas
        ..drawPath(diamond, Paint()..color = colors.surface)
        ..drawPath(diamond, line(1));
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.colors != colors;
}
