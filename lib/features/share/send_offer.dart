import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/widgets.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/clock.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/features/session/session_state.dart';
import 'package:adhkari/features/share/picture_sender.dart';
import 'package:adhkari/features/share/share_card.dart';
import 'package:adhkari/features/share/share_sheet.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// A text of up to this length makes a picture that reads well even small.
const int _shortText = 160;

/// One short dhikr of those that were just read, another one on another day,
/// or null when none was read.
Dhikr? dhikrToSend(List<SessionItem> items, DateTime now) {
  final read = [
    for (final item in items)
      if (item.count > 0 && item.dhikr.isCounted) item.dhikr,
  ];
  if (read.isEmpty) return null;
  final short = [
    for (final d in read)
      if (d.text.length <= _shortText) d,
  ];
  if (short.isEmpty) {
    return read.reduce((a, b) => b.text.length < a.text.length ? b : a);
  }
  final day = DateTime.utc(now.year, now.month, now.day);
  return short[day.difference(DateTime.utc(2000)).inDays % short.length];
}

/// The quiet suggestion under the end of a wird: a small picture of a dhikr
/// that was just read, one tap to send it and one to wave it away. Nothing is
/// shown in senior mode, and [SendOffer] says how often it may come.
class SendOfferCard extends ConsumerStatefulWidget {
  const SendOfferCard(this.items, {super.key});

  final List<SessionItem> items;

  @override
  ConsumerState<SendOfferCard> createState() => _SendOfferCardState();
}

class _SendOfferCardState extends ConsumerState<SendOfferCard> {
  /// Decided once, so that it does not come and go while the view is open.
  Dhikr? _dhikr;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    final now = ref.read(clockProvider)();
    final day = settings.dayKeyAt(now);
    if (settings.seniorMode || !settings.sendOffer.mayShowOn(day)) return;
    _dhikr = dhikrToSend(widget.items, now);
    if (_dhikr == null) return;
    // A provider must not change while the tree is built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _change((o) => o.shownOn(day));
    });
  }

  void _change(SendOffer Function(SendOffer) edit) => unawaited(
    ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(sendOffer: edit(s.sendOffer))),
  );

  @override
  Widget build(BuildContext context) {
    final dhikr = _dhikr;
    if (dhikr == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final settings = ref.watch(settingsProvider);
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSpacing.unit * 2),
      child: AppCard(
        variant: AppCardVariant.outlined,
        padding: EdgeInsetsDirectional.zero,
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.large),
                  onTap: () {
                    _change((o) => o.shared());
                    unawaited(showShareSheet(context, dhikr));
                  },
                  child: Padding(
                    padding: const EdgeInsetsDirectional.all(12),
                    child: Row(
                      children: [
                        ExcludeSemantics(
                          child: SizedBox(
                            width: 72,
                            height: 84,
                            child: ShareThumbnail(
                              ShareCard(
                                shareCardData(
                                  dhikr,
                                  settings,
                                  link: ref.watch(appLinkProvider),
                                ),
                                key: const ValueKey('sendOfferPicture'),
                                look: chosenLook(context, settings),
                                // A post has no empty room at the top and the
                                // foot, so it reads better this small.
                                format: ShareFormat.post,
                              ),
                              border: colors.border,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.inviteSendDhikr,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: () {
                _change((o) => o.dismissed());
                setState(() => _dhikr = null);
              },
              tooltip: l10n.inviteNotNow,
              color: colors.textSecondary,
              icon: const Icon(AppIcons.close, size: AppIconSize.inline),
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}
