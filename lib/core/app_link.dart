import 'package:adhkari/core/host.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The public page of the app, with the slash at its end. Shared pictures keep
/// it forever, so it must be a page that stays: the page itself leads to the
/// file of the app or to the store. The capital letter matters.
const String appPageUrl = 'https://ahmedsaeedzahran2515.github.io/Adhkari/';

/// The app in the App Store. The page above offers the Android file, which an
/// iPhone app may not point to.
const String appStoreUrl = 'https://apps.apple.com/app/id6854863574';

/// Null in a build without a page: no link and no QR code is then shown.
final appLinkProvider = Provider<String?>(
  (_) => isIOS ? appStoreUrl : appPageUrl,
);

/// The page that opens a wird of someone else, or null when there is none and
/// the code travels by itself. The App Store page cannot pass it on.
final wirdPageProvider = Provider<String?>(
  (ref) => isIOS ? null : ref.watch(appLinkProvider),
);

/// Opens the wird of [code] in the app through the page of the app. The part
/// after "#" never reaches a server.
String wirdLink(String page, String code) =>
    '$page${page.endsWith('/') ? '' : '/'}#w=$code';
