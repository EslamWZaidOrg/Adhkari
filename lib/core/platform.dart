import 'package:adhkari/core/host.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What happened to a shared picture.
enum ImageShare { opened, notInstalled, failed }

/// What happened to a picture that was saved.
enum ImageSave { saved, cancelled, failed }

/// Small features of the phone that do not justify a package. The other side is
/// MainActivity.kt on Android and PlatformPlugin.swift on an iPhone.
class PlatformBridge {
  PlatformBridge() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'volumeKey') onVolumeKey?.call();
      if (call.method == 'incoming') onIncoming?.call();
    });
  }

  static const _channel = MethodChannel('adhkari/platform');

  void Function()? onVolumeKey;

  /// Called when another app hands a link or a text to the running app.
  void Function()? onIncoming;

  /// The link or text that another app handed to this one, once, or null. It
  /// can be anything, from anyone.
  Future<String?> takeIncomingText() =>
      _channel.invokeMethod<String>('takeIncoming');

  /// A tick for a count, a longer one when a dhikr is complete. Its own
  /// vibration: the touch feedback of the system is off on many phones.
  Future<void> vibrate({required bool strong}) =>
      _channel.invokeMethod('vibrate', strong);

  Future<void> keepScreenOn(bool on) =>
      _channel.invokeMethod('keepScreenOn', on);

  /// While on, the volume buttons call [onVolumeKey] instead of changing the
  /// volume.
  Future<void> captureVolumeKeys(bool on) async {
    // Apple does not let an app take over these buttons.
    if (isIOS) return;
    await _channel.invokeMethod<void>('captureVolumeKeys', on);
  }

  /// Returns false when no app can handle it.
  Future<bool> composeEmail({
    required String to,
    required String subject,
    required String body,
  }) async =>
      await _channel.invokeMethod<bool>('composeEmail', {
        'to': to,
        'subject': subject,
        'body': body,
      }) ??
      false;

  /// Offers [text] to other apps. Returns false when no app can take it.
  Future<bool> shareText(String text) async =>
      await _channel.invokeMethod<bool>('shareText', text) ?? false;

  /// Whether the installed app is one whole file that works on other phones. An
  /// app from the store can be in pieces made for this phone only.
  Future<bool> canShareApp() async =>
      await _channel.invokeMethod<bool>('canShareApp') ?? false;

  /// Offers the installed app itself, as a file, to other apps. Returns false
  /// when it could not be prepared.
  Future<bool> shareApp() async =>
      await _channel.invokeMethod<bool>('shareApp') ?? false;

  /// Offers PNG pictures to other apps, or hands them straight to the app of
  /// [package], with [text] next to them. MainActivity also tries the business
  /// edition of WhatsApp.
  Future<ImageShare> shareImages(
    List<Uint8List> pngs, {
    String? package,
    String? text,
  }) async {
    final result = await _channel.invokeMethod<String>('shareImages', {
      'images': pngs,
      'package': ?package,
      'text': ?text,
    });
    return ImageShare.values.asNameMap()[result] ?? ImageShare.failed;
  }

  /// Which of [packages] are installed. They must be listed in the queries of
  /// the manifest.
  Future<Set<String>> installedPackages(List<String> packages) async => {
    ...?await _channel.invokeListMethod<String>('installedPackages', packages),
  };

  /// The icon of the installed app of [package] as a PNG, or null. The package
  /// must be listed in the queries of the manifest.
  Future<Uint8List?> appIcon(String package) =>
      _channel.invokeMethod<Uint8List>('appIcon', package);

  /// Puts a picture in the gallery, or, before Android 10, where the user
  /// says.
  Future<ImageSave> saveImage(Uint8List png, String name) async {
    final result = await _channel.invokeMethod<String>('saveImage', {
      'bytes': png,
      'name': name,
    });
    return ImageSave.values.asNameMap()[result] ?? ImageSave.failed;
  }

  /// Opens a web address in the browser.
  Future<bool> openLink(String url) async =>
      await _channel.invokeMethod<bool>('openLink', url) ?? false;

  Future<bool> openBatterySettings() async =>
      await _channel.invokeMethod<bool>('openBatterySettings') ?? false;

  /// Whether Android leaves the app out of its battery saving, or null when
  /// the phone does not say.
  Future<bool?> ignoresBatteryLimits() =>
      _channel.invokeMethod<bool>('ignoresBatteryLimits');

  /// Lets the user pick a place for the file. Returns false when cancelled.
  Future<bool> saveFile(String name, String content) async =>
      await _channel.invokeMethod<bool>('saveFile', {
        'name': name,
        'content': content,
      }) ??
      false;

  /// Returns null when cancelled.
  Future<String?> openFile() => _channel.invokeMethod<String>('openFile');
}

final platformProvider = Provider<PlatformBridge>((ref) => PlatformBridge());
