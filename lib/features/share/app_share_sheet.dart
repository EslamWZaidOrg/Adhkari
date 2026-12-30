import 'package:adhkari/features/stats/usage_counts.dart';
import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/app_icon_badge.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/day_logic.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/share/invite_card.dart';
import 'package:adhkari/features/share/picture_sender.dart';
import 'package:adhkari/features/share/share_card.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Sends the app itself: an invitation picture and a short friendly text.
Future<void> showAppShareSheet(BuildContext context) =>
    showShareModal(context, const AppShareSheet());

/// The quiet row that opens [showAppShareSheet].
class ShareAppRow extends StatelessWidget {
  const ShareAppRow({this.grouped = true, super.key});

  /// Off inside a card, which is never put inside another.
  final bool grouped;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The icon gives its room to the text on a narrow phone with large text.
    final narrow =
        hasLargeText(context) && MediaQuery.sizeOf(context).width < 360;
    final row = NavRow(
      icon: narrow ? null : AppIcons.gift,
      title: l10n.inviteAction,
      subtitle: l10n.inviteSubtitle,
      onTap: () => showAppShareSheet(context),
    );
    return grouped
        ? ListGroup(children: [row])
        : Material(type: MaterialType.transparency, child: row);
  }
}

/// Whether the file of the app can be sent from this phone.
final canShareAppProvider = FutureProvider<bool>((ref) async {
  try {
    return await ref.watch(platformProvider).canShareApp();
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
});

/// Once a day in the sharing card of the home screen: send the app to someone, each day someone
/// else. It goes when the app was sent or it was waved away, and comes back on
/// the next day. The settings turn it off for good.
class DailyAppOffer extends ConsumerWidget {
  const DailyAppOffer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    final day = ref.watch(todayProvider);
    final titles = [
      l10n.inviteDailyParents,
      l10n.inviteDailyFriend,
      l10n.inviteDailyFamily,
      l10n.inviteDailyMissed,
    ];
    final title = titles[daysBetween('2000-01-01', day) % titles.length];
    return Material(
      type: MaterialType.transparency,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.medium),
                onTap: () => showAppShareSheet(context),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 4, 14),
                  child: Row(
                    children: [
                      if (!hasLargeText(context)) ...[
                        const ExcludeSemantics(child: AppIconBadge(size: 44)),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: theme.titleSmall),
                            const SizedBox(height: 2),
                            Text(
                              l10n.inviteDailyAction,
                              style: theme.bodySmall?.copyWith(
                                color: colors.gold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: () => markAppOfferDone(ref),
            tooltip: l10n.inviteNotToday,
            color: colors.textSecondary,
            icon: const Icon(AppIcons.close, size: AppIconSize.inline),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

/// Nothing more is suggested today.
void markAppOfferDone(WidgetRef ref) {
  final day = ref.read(todayProvider);
  ref
      .read(settingsProvider.notifier)
      .change((s) => s.copyWith(appOffer: s.appOffer.doneOn(day)))
      .ignore();
}

/// The invitation text in the language of the app. It speaks of getting the
/// app only when there is a [link] to it.
String inviteText(AppLocalizations l10n, String? link) =>
    link == null ? l10n.inviteTextPlain : l10n.inviteTextLink(link);

class AppShareSheet extends ConsumerStatefulWidget {
  const AppShareSheet({super.key});

  @override
  ConsumerState<AppShareSheet> createState() => _AppShareSheetState();
}

class _AppShareSheetState extends ConsumerState<AppShareSheet>
    with PictureSender {
  /// The height of a post over its width decides how the preview is framed.
  static const _postAspectLinked = 0.8;
  static const _postAspectPlain = 0.95;

  @override
  List<Widget> picturesToSend() {
    final settings = ref.read(settingsProvider);
    return [
      InviteCard(
        look: chosenLook(settings),
        format: settings.share.format,
        link: ref.read(appLinkProvider),
      ),
    ];
  }

  @override
  String textToSend() =>
      inviteText(AppLocalizations.of(context), ref.read(appLinkProvider));

  /// The link can be tapped only in the text.
  @override
  bool get sendsTextWithPictures => true;

  @override
  void onSent() => markAppOfferDone(ref);

  @override
  String? get sharedId => appShareId;

  void _remember(SharePrefs Function(SharePrefs) edit) {
    setState(clearMessage);
    ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(share: edit(s.share)))
        .ignore();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final arabic = lookupAppLocalizations(const Locale('ar'));
    final settings = ref.watch(settingsProvider);
    final link = ref.watch(appLinkProvider);
    final look = chosenLook(settings);
    final format = settings.share.format;
    final screen = MediaQuery.sizeOf(context).height;
    return ShareSheetBody(
      title: l10n.inviteAction,
      offScreen: offScreen,
      children: [
        LookCarousel(
          look: look,
          onSelected: (look) => _remember((p) => p.copyWith(look: look.name)),
          height: (screen * 0.4).clamp(200.0, 440.0),
          aspect: format == ShareFormat.story
              ? shareWidth / storyHeight
              : link == null
              ? _postAspectPlain
              : _postAspectLinked,
          semanticsValue: [
            arabic.shareAppName,
            for (final (_, line) in inviteLines(arabic)) line,
          ].join('\n'),
          picture: (option) => InviteCard(
            look: option,
            format: format,
            link: link,
            key: option == look ? const ValueKey('invitePreviewCard') : null,
          ),
        ),
        ShareFormatChips(
          format: format,
          onSelected: busy
              ? null
              : (value) => _remember((p) => p.copyWith(format: value)),
        ),
        const SizedBox(height: 12),
        ...sendChoices,
        // For someone near, or while the app is in no store.
        if (ref.watch(canShareAppProvider).value ?? false) ...[
          const SizedBox(height: 16),
          ListGroup(
            children: [
              NavRow(
                icon: hasLargeText(context) ? null : AppIcons.appFile,
                title: l10n.inviteFile,
                subtitle: l10n.inviteFileNote,
                onTap: busy ? null : sendAppFile,
              ),
            ],
          ),
        ],
      ],
    );
  }
}
