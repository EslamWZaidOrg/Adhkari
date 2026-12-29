import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/home/layout.dart';
import 'package:adhkari/features/share/invite_card.dart';
import 'package:adhkari/features/share/picture_sender.dart';
import 'package:adhkari/features/share/share_card.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Sends the app itself: an invitation picture and a short friendly text.
Future<void> showAppShareSheet(BuildContext context) =>
    showShareModal(context, const AppShareSheet());

/// The quiet row that opens [showAppShareSheet].
class ShareAppRow extends StatelessWidget {
  const ShareAppRow({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The icon gives its room to the text on a narrow phone with large text.
    final narrow =
        hasLargeText(context) && MediaQuery.sizeOf(context).width < 360;
    return ListGroup(
      children: [
        NavRow(
          icon: narrow ? null : AppIcons.gift,
          title: l10n.inviteAction,
          subtitle: l10n.inviteSubtitle,
          onTap: () => showAppShareSheet(context),
        ),
      ],
    );
  }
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
  static const _postAspectLinked = 0.68;
  static const _postAspectPlain = 0.95;

  @override
  List<Widget> picturesToSend() {
    final settings = ref.read(settingsProvider);
    return [
      InviteCard(
        look: chosenLook(context, settings),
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
    final look = chosenLook(context, settings);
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
      ],
    );
  }
}
