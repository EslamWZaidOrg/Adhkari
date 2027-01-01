/// The Firebase values of this copy of the app, read from
/// assets/config/firebase.properties. Pure, so that it can be tested.
library;

const pushConfigAsset = 'assets/config/firebase.properties';

class PushConfig {
  const PushConfig({
    required this.projectId,
    required this.senderId,
    required this.apiKey,
    required this.appId,
  });

  final String projectId;
  final String senderId;
  final String apiKey;
  final String appId;

  /// Null while any value of this app is missing: then there is no push.
  static PushConfig? parse(
    String properties, {
    required bool ios,
    required bool dev,
  }) {
    final values = <String, String>{};
    for (final line in properties.split('\n')) {
      final text = line.trim();
      final at = text.indexOf('=');
      if (text.startsWith('#') || at < 0) continue;
      values[text.substring(0, at).trim()] = text.substring(at + 1).trim();
    }
    final app = '${ios ? 'ios' : 'android'}${dev ? 'Dev' : ''}';
    final found = [
      for (final key in ['projectId', 'senderId', '$app.apiKey', '$app.appId'])
        values[key] ?? '',
    ];
    if (found.any((v) => v.isEmpty)) return null;
    return PushConfig(
      projectId: found[0],
      senderId: found[1],
      apiKey: found[2],
      appId: found[3],
    );
  }
}
