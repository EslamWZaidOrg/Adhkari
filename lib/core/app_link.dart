import 'package:adhkari/core/host.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The app in the two stores.
const String playStoreUrl =
    'https://play.google.com/store/apps/details?id=app.adhkari.android';
const String appStoreUrl = 'https://apps.apple.com/app/id6854863574';

/// The web page of the app, with the slash at its end. It carries a wird to
/// someone else, which a store page cannot do.
const String appPageUrl = 'https://adhkariapp.pages.dev/';

/// The one link the app is shared with (site/get): it sends each device to its
/// own store, whichever phone it was sent from.
const String getAppUrl = '${appPageUrl}get/';

/// What is shared, written and in the QR code. Null in a build without one: no
/// link and no QR code is then shown.
final appLinkProvider = Provider<String?>((_) => getAppUrl);

/// Where this phone updates the app: its own store, not the shared link.
final storeLinkProvider = Provider<String?>((ref) {
  final link = ref.watch(appLinkProvider);
  if (link != getAppUrl) return link;
  return isIOS ? appStoreUrl : playStoreUrl;
});

/// The page that opens a wird of someone else, or null when there is none and
/// the code travels by itself.
final wirdPageProvider = Provider<String?>((ref) {
  final link = ref.watch(appLinkProvider);
  if (link == null) return null;
  return link == getAppUrl ? appPageUrl : link;
});

/// Opens the wird of [code] in the app through the page of the app. The part
/// after "#" never reaches a server.
String wirdLink(String page, String code) =>
    '$page${page.endsWith('/') ? '' : '/'}#w=$code';
