import Flutter
import UIKit
import UserNotifications
import flutter_local_notifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // "Remind me later" runs Dart without a window, which needs the plugins too.
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let registry = engineBridge.pluginRegistry
    if let registrar = registry.registrar(forPlugin: "AdhkariPlatform") {
      PlatformPlugin.register(with: registrar)
    }
    if let registrar = registry.registrar(forPlugin: "AdhkariLocation") {
      LocationPlugin.register(with: registrar)
    }
    if let registrar = registry.registrar(forPlugin: "AdhkariAudio") {
      AudioPlugin.register(with: registrar)
    }
    if let registrar = registry.registrar(forPlugin: "AdhkariVoice") {
      VoicePlugin.register(with: registrar)
    }
    if let registrar = registry.registrar(forPlugin: "AdhkariCompass") {
      CompassPlugin.register(with: registrar)
    }
  }
}
