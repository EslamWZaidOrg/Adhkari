import 'package:adhkari/app/icons.dart';
import 'package:material_ui/material_ui.dart';

const String whatsAppPackage = 'com.whatsapp';

/// The editions of WhatsApp, the usual one first. Also in the queries of
/// AndroidManifest.xml.
const List<String> whatsAppPackages = [whatsAppPackage, 'com.whatsapp.w4b'];

/// An app that the sheet names when it is installed, by any of its editions.
/// The names are brand names, the same in both languages. We may not ship their
/// logos, so the sheet asks Android for the icon of the installed app, and the
/// neutral [icon] shows only when there is none.
enum ShareTarget {
  telegram('Telegram', AppIcons.telegram, [
    'org.telegram.messenger',
    'org.telegram.messenger.web',
  ]),
  facebook('Facebook', AppIcons.facebook, [
    'com.facebook.katana',
    'com.facebook.lite',
  ]),
  instagram('Instagram', AppIcons.instagram, ['com.instagram.android']),
  messenger('Messenger', AppIcons.messenger, [
    'com.facebook.orca',
    'com.facebook.mlite',
  ]);

  const ShareTarget(this.label, this.icon, this.packages);

  final String label;
  final IconData icon;

  /// Also listed in the queries of AndroidManifest.xml.
  final List<String> packages;
}
