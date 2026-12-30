import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/router.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/share/picture_sender.dart';
import 'package:adhkari/features/share/share_card.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/features/suggestions/suggestion_controller.dart';
import 'package:adhkari/features/suggestions/suggestion_labels.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The picture of the day, or of Thursday or Friday, ready on the home screen:
/// the finished picture, small, beside one button to send it.
class ShareTodayCard extends ConsumerWidget {
  const ShareTodayCard(this.dhikr, {super.key});

  final Dhikr dhikr;

  static const _width = 92.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final senior = ref.watch(settingsProvider.select((s) => s.seniorMode));
    final slot = ref.watch(shareMomentProvider.select((m) => m.slot));
    final title = switch (slot) {
      ShareSlot.thursday => l10n.dailyThursdayTitle,
      ShareSlot.friday => l10n.dailyFridayTitle,
      null => l10n.dailyTitle,
    };
    void send() => showShareSheet(context, dhikr);
    // The picture leads to the whole text.
    void read() => context.push(AppRoutes.dhikr(dhikr.id));

    final large = senior || hasLargeText(context);

    final heading = Semantics(
      header: true,
      child: Text(title, style: theme.titleMedium),
    );
    final picture = Semantics(
      container: true,
      button: true,
      image: true,
      label: '${l10n.kindName(dhikr)}: ${dhikr.text}',
      onTap: read,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: read,
        child: SharePreview(dhikr, width: _width),
      ),
    );
    final button = FilledButton.tonalIcon(
      onPressed: send,
      style: FilledButton.styleFrom(
        backgroundColor: context.colors.gold.withValues(alpha: 0.14),
        foregroundColor: context.colors.text,
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 12),
      ),
      icon: const Icon(AppIcons.send, size: AppIconSize.inline),
      label: Text(l10n.homeSendWhatsApp, textAlign: TextAlign.center),
    );
    final another = senior
        ? null
        : TextButton.icon(
            onPressed: () => ref.read(suggestionProvider.notifier).next(),
            icon: const Icon(AppIcons.refresh, size: AppIconSize.inline),
            label: Text(l10n.dailyAnother),
          );

    // Large words need the whole width, so the buttons go under the picture.
    if (large) {
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                picture,
                const SizedBox(width: 16),
                Expanded(child: heading),
              ],
            ),
            const SizedBox(height: 12),
            button,
            ?another,
          ],
        ),
      );
    }
    return AppCard(
      child: Row(
        children: [
          picture,
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                heading,
                const SizedBox(height: 2),
                Text(l10n.dailyReady, style: theme.bodySmall),
                const SizedBox(height: 10),
                button,
                ?another,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The finished picture, scaled down: the look, size and details that were chosen
/// last. It is planned once for each dhikr and choice, because planning
/// measures the text many times.
class SharePreview extends ConsumerStatefulWidget {
  const SharePreview(this.dhikr, {required this.width, super.key});

  final Dhikr dhikr;
  final double width;

  @override
  ConsumerState<SharePreview> createState() => _SharePreviewState();
}

class _SharePreviewState extends ConsumerState<SharePreview> {
  Object? _plannedFor;
  late ShareFrame _frame;

  ShareFrame _plan(AppSettings settings, ShareLook look) {
    final data = shareCardData(
      widget.dhikr,
      settings,
      link: ref.read(appLinkProvider),
    );
    // A text that no Status can hold is shown as a post.
    return (planShare(data, settings.share.format, large: look.large) ??
            planShare(data, ShareFormat.post, large: look.large)!)
        .first;
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final look = chosenLook(settings);
    final key = (widget.dhikr.id, settings.share, settings.language, look);
    if (key != _plannedFor) {
      _plannedFor = key;
      _frame = _plan(settings, look);
    }
    return SizedBox(
      width: widget.width,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.small),
          border: Border.all(color: context.colors.border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.small),
          child: ConstrainedBox(
            // As tall as a Status at the most.
            constraints: BoxConstraints(maxHeight: widget.width * 16 / 9),
            child: RepaintBoundary(
              child: FittedBox(child: ShareCard.of(_frame, look: look)),
            ),
          ),
        ),
      ),
    );
  }
}
