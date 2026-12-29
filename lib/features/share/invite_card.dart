import 'package:adhkari/app/icons.dart';
import 'package:adhkari/app/tokens.dart';
import 'package:adhkari/app/widgets/app_icon_badge.dart';
import 'package:adhkari/app/widgets/gold_divider.dart';
import 'package:adhkari/app/widgets/icon_tile.dart';
import 'package:adhkari/features/share/qr_plate.dart';
import 'package:adhkari/features/share/share_card.dart';
import 'package:adhkari/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// What the app offers, one short line each, true of the app as it is. The
/// picture is Arabic in both languages, like the picture of a dhikr.
List<(IconData, String)> inviteLines(AppLocalizations l10n) => [
  (AppIcons.morning, l10n.inviteLineAdhkar),
  (AppIcons.compass, l10n.inviteLinePrayer),
  (AppIcons.blocked, l10n.inviteLineOffline),
];

/// The invitation to the app, in the same looks and sizes as a shared dhikr.
/// With no [link] it only names the app: no code and no word about getting it
/// from anywhere.
class InviteCard extends StatelessWidget {
  const InviteCard({
    required this.look,
    required this.format,
    this.link,
    super.key,
  });

  final ShareLook look;
  final ShareFormat format;
  final String? link;

  /// The side of the tile before each line.
  static const double _lineIcon = 82;

  @override
  Widget build(BuildContext context) {
    final l10n = lookupAppLocalizations(const Locale('ar'));
    final colors = look.colors;
    TextStyle style(double size, Color color, [FontWeight? weight]) =>
        TextStyle(
          inherit: false,
          fontFamily: AppFonts.ui,
          fontSize: size,
          fontWeight: weight ?? FontWeight.w400,
          height: 1.6,
          letterSpacing: 0,
          color: color,
        );

    final link = this.link;
    final plate = link == null
        ? null
        : QrPlate(
            link,
            border: colors.goldBright,
            symbol: 250,
            key: const ValueKey('inviteQr'),
          );
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (plate == null)
          const AppIconBadge(size: 240)
        else
          // The icon on the right and the code beside it, equally large.
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIconBadge(size: plate.side),
              const SizedBox(width: 48),
              plate,
            ],
          ),
        const SizedBox(height: 24),
        Text(
          l10n.shareAppName,
          textAlign: TextAlign.center,
          style: style(84, colors.gold, FontWeight.w600),
        ),
        if (plate != null)
          Text(
            l10n.inviteScan,
            textAlign: TextAlign.center,
            style: style(40, colors.textSecondary),
          ),
        const SizedBox(height: 16),
        const SizedBox(
          width: 432,
          height: 48,
          child: FittedBox(child: GoldDivider()),
        ),
        const SizedBox(height: 32),
        // One column, so that the icons stand under one another.
        IntrinsicWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, (icon, text)) in inviteLines(l10n).indexed) ...[
                if (i > 0) const SizedBox(height: 28),
                Row(
                  children: [
                    IconTile(icon, size: _lineIcon),
                    const SizedBox(width: 26),
                    Text(text, style: style(42, colors.text)),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );

    return ShareCanvas(
      look: look,
      format: format,
      body: body,
      footer: const SizedBox.shrink(),
    );
  }
}
