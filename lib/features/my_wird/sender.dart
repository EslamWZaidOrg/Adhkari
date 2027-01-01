/// What travels with a sent dhikr or wird: who sent it, the message that
/// carries one dhikr, and the answer to the sender. Nothing here is stored or
/// counted.
library;

import 'dart:async';

import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/labels.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/core/app_link.dart';
import 'package:adhkari/core/content.dart';
import 'package:adhkari/core/platform.dart';
import 'package:adhkari/core/settings.dart';
import 'package:adhkari/core/wird_code.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Who sent it, as the message and the screen that opens it both say. [count]
/// is how many adhkar came; one hadith is not called a dhikr.
String senderGreeting(
  AppLocalizations l10n, {
  required String name,
  required int count,
  bool hadith = false,
}) {
  final from = cleanWirdName(name);
  if (count > 1) {
    return from.isEmpty ? l10n.passWird : l10n.passWirdFrom(from);
  }
  if (hadith) {
    return from.isEmpty ? l10n.passHadith : l10n.passHadithFrom(from);
  }
  return from.isEmpty ? l10n.passDhikr : l10n.passDhikrFrom(from);
}

/// When [dhikr] is said, or else the name of its section.
String? sharedTitleOf(AppLocalizations l10n, Dhikr dhikr) {
  if (l10n.occasionOf(dhikr) case final occasion?) return occasion;
  if (dhikr.kinds.isNotEmpty) return l10n.wirdName(dhikr.kinds.first);
  final chapter =
      dhikr.chapters.where((c) => c != Chapter.best).firstOrNull ??
      dhikr.chapters.firstOrNull;
  return chapter == null ? null : l10n.chapterName(chapter);
}

/// The short message with a link that opens [dhikr] in the app, or null when it
/// cannot be carried. It holds no words of the dhikr.
String? composeDhikrLinkMessage(
  AppLocalizations l10n,
  Dhikr dhikr, {
  required String page,
  String name = '',
}) {
  final code = encodeWirdCode([
    (id: dhikr.id, times: dhikr.repeat),
  ], name: name);
  if (code == null) return null;
  return [
    senderGreeting(l10n, name: name, count: 1, hadith: !dhikr.isCounted),
    ?sharedTitleOf(l10n, dhikr),
    '',
    l10n.familyMessageLink,
    wirdLink(page, code),
  ].join('\n');
}

/// Keeps a typed name as short as a code can carry.
final senderNameFormatter = TextInputFormatter.withFunction(
  (old, next) => next.text.runes.length > maxWirdNameLength ? old : next,
);

extension RememberSender on SettingsController {
  Future<void> rememberSender(String name) => change(
    (s) => s.copyWith(share: s.share.copyWith(senderName: cleanWirdName(name))),
  );
}

/// The adhkar that were received and not answered yet. Only in memory.
final replyOwedProvider = NotifierProvider<ReplyOwed, Set<String>>(
  ReplyOwed.new,
);

class ReplyOwed extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void owe(Set<String> ids) => state = ids;

  void clear() => state = const {};
}

/// Whether everything that was received is among what was just [read].
bool replyDue(Set<String> owed, Set<String> read) =>
    owed.isNotEmpty && read.containsAll(owed);

/// Hands [text] to WhatsApp, where the user picks the chat, or else to whatever
/// can send text. False when nothing took it.
Future<bool> sendToChat(PlatformBridge platform, String text) async {
  try {
    final link = 'whatsapp://send?text=${Uri.encodeComponent(text)}';
    if (await platform.openLink(link)) return true;
    return await platform.shareText(text);
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

/// Offers, once, to tell the sender that what they sent was read. Where nothing
/// is owed it shows [otherwise].
class ReplyOffer extends ConsumerStatefulWidget {
  const ReplyOffer({required this.read, this.otherwise, super.key});

  final Set<String> read;
  final Widget? otherwise;

  @override
  ConsumerState<ReplyOffer> createState() => _ReplyOfferState();
}

class _ReplyOfferState extends ConsumerState<ReplyOffer> {
  /// Decided once, so that it does not come and go while the view is open.
  late final bool _due = replyDue(ref.read(replyOwedProvider), widget.read);
  bool _sent = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (!_due) return;
    // A provider must not change while the tree is built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(replyOwedProvider.notifier).clear();
    });
  }

  Future<void> _send() async {
    final text = AppLocalizations.of(context).passReplyText;
    final sent = await sendToChat(ref.read(platformProvider), text);
    if (!mounted) return;
    setState(() {
      _sent = sent;
      _failed = !sent;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_due) return widget.otherwise ?? const SizedBox.shrink();
    if (_sent) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.screenMargin,
        vertical: AppSpacing.unit / 2,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton.icon(
            onPressed: _send,
            icon: const Icon(AppIcons.send),
            label: Text(l10n.passReply, textAlign: TextAlign.center),
          ),
          if (_failed)
            Semantics(
              liveRegion: true,
              child: Text(l10n.shareFailed, textAlign: TextAlign.center),
            ),
        ],
      ),
    );
  }
}
