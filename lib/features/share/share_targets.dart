import 'package:adhkari/app/icons.dart';
import 'package:material_ui/material_ui.dart';

const String whatsAppPackage = 'com.whatsapp';

/// An app that the sheet names when it is installed, by any of its editions.
/// The names are brand names, the same in both languages, and the icons are
/// neutral: we have no license for a logo.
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
