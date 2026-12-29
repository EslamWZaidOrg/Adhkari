import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The public page of the app, without a slash at its end, or null while there
/// is none. Shared pictures keep it forever, so it must be a page that stays:
/// the page itself leads to the store. While it is null no link and no QR code
/// is shown anywhere, so that nobody is sent to a page that does not exist.
const String? appPageUrl = null;

final appLinkProvider = Provider<String?>((_) => appPageUrl);

/// Opens the wird of [code] in the app through the page of the app. The part
/// after "#" never reaches a server.
String wirdLink(String page, String code) => '$page/#w=$code';
