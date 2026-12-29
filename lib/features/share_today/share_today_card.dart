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
/// a small view of the finished picture and one button to send it.
class ShareTodayCard extends ConsumerWidget {
  const ShareTodayCard(this.dhikr, {super.key});

  final Dhikr dhikr;

  static const _miniature = 104.0;
  static const _large = 188.0;
  static const _stacked = 150.0;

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
    // Side by side while the words keep their room.
    final stacked =
        senior ||
        hasLargeText(context) ||
        MediaQuery.sizeOf(context).width < 340;
    void send() => showShareSheet(context, dhikr);
    // The picture is small: it leads to the whole text.
    void read() => context.push(AppRoutes.dhikr(dhikr.id));

    final picture = Semantics(
      container: true,
      button: true,
      image: true,
      label: '${l10n.kindName(dhikr)}: ${dhikr.text}',
      onTap: read,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: read,
        child: SharePreview(
          dhikr,
          width: senior
              ? _large
              : stacked
              ? _stacked
              : _miniature,
        ),
      ),
    );
    final align = stacked ? TextAlign.center : TextAlign.start;
    final heading = <Widget>[
      Semantics(
        header: true,
        child: Text(title, textAlign: align, style: theme.titleLarge),
      ),
      const SizedBox(height: 2),
      Text(l10n.dailyReady, textAlign: align, style: theme.bodySmall),
      const SizedBox(height: 12),
    ];
    final actions = <Widget>[
      OutlinedButton.icon(
        onPressed: send,
        icon: const Icon(AppIcons.share, size: AppIconSize.inline),
        label: Text(l10n.dailySend),
      ),
      if (!senior) ...[
        const SizedBox(height: 4),
        TextButton.icon(
          onPressed: () => ref.read(suggestionProvider.notifier).next(),
          icon: const Icon(AppIcons.refresh, size: AppIconSize.inline),
          label: Text(l10n.dailyAnother),
        ),
      ],
    ];

    return AppCard(
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...heading,
                Center(child: picture),
                const SizedBox(height: 12),
                ...actions,
              ],
            )
          : Row(
              children: [
                picture,
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [...heading, ...actions],
                  ),
                ),
              ],
            ),
    );
  }
}

/// The finished picture, small: the look, size and details that were chosen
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
