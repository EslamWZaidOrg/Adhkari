import 'package:adhkari/core/host.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The app in the two stores.
const String playStoreUrl =
    'https://play.google.com/store/apps/details?id=app.adhkari.android';
const String appStoreUrl = 'https://apps.apple.com/app/id6854863574';

/// The web page of the app, with the slash at its end. It carries a wird to
/// someone else, which a store page cannot do.
const String appPageUrl = 'https://adhkariapp.pages.dev/';

/// What is shared: the store of this phone. Null in a build without one: no
/// link and no QR code is then shown.
final appLinkProvider = Provider<String?>(
  (_) => isIOS ? appStoreUrl : playStoreUrl,
);

/// The page that opens a wird of someone else, or null when there is none and
/// the code travels by itself. The iPhone has no such page yet.
final wirdPageProvider = Provider<String?>((ref) {
  final link = ref.watch(appLinkProvider);
  if (isIOS || link == null) return null;
  return link == playStoreUrl ? appPageUrl : link;
});

/// Opens the wird of [code] in the app through the page of the app. The part
/// after "#" never reaches a server.
String wirdLink(String page, String code) =>
    '$page${page.endsWith('/') ? '' : '/'}#w=$code';
