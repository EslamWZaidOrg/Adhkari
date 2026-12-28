import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Small Android features that do not justify a package. The other side is
/// MainActivity.kt.
class PlatformBridge {
  PlatformBridge() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'volumeKey') onVolumeKey?.call();
    });
  }

  static const _channel = MethodChannel('adhkari/platform');

  void Function()? onVolumeKey;

  Future<void> keepScreenOn(bool on) =>
      _channel.invokeMethod('keepScreenOn', on);

  /// While on, the volume buttons call [onVolumeKey] instead of changing the
  /// volume.
  Future<void> captureVolumeKeys(bool on) =>
      _channel.invokeMethod('captureVolumeKeys', on);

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

  /// Opens a web address in the browser. The app itself never goes online.
  Future<bool> openLink(String url) async =>
      await _channel.invokeMethod<bool>('openLink', url) ?? false;

  Future<bool> openBatterySettings() async =>
      await _channel.invokeMethod<bool>('openBatterySettings') ?? false;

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
