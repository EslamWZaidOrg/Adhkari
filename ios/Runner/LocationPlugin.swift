import CoreLocation
import Flutter
import UIKit

/// The iPhone side of lib/core/location.dart: one reading of the location, only
/// while the app is used. Nothing runs in the background.
final class LocationPlugin: NSObject, FlutterPlugin, CLLocationManagerDelegate {
  private static let timeout: TimeInterval = 30
  private static let better: TimeInterval = 4
  private static let recent: TimeInterval = 10 * 60
  private static let good: CLLocationAccuracy = 100
  private static let coarse: CLLocationAccuracy = 2000

  private let manager = CLLocationManager()
  private var waiting: [FlutterResult] = []
  private var best: CLLocation?
  private var running = false
  private var timer: Timer?

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = LocationPlugin()
    instance.manager.delegate = instance
    instance.manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    let channel = FlutterMethodChannel(
      name: "adhkari/location", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  private var permitted: Bool {
    manager.authorizationStatus == .authorizedWhenInUse
      || manager.authorizationStatus == .authorizedAlways
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "find":
      find(ask: (call.arguments as? [String: Any])?["ask"] as? Bool ?? false, result)
    case "cancel":
      finish(nil, "cancelled")
      result(nil)
    case "permitted":
      result(permitted)
    // An app may only open its own page in the settings.
    case "appSettings", "locationSettings":
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func find(ask: Bool, _ result: @escaping FlutterResult) {
    switch manager.authorizationStatus {
    case .notDetermined:
      if !ask { return result(FlutterError(code: "denied", message: nil, details: nil)) }
      waiting.append(result)
      manager.requestWhenInUseAuthorization()
    case .denied, .restricted:
      // An iPhone asks once; after that only its settings can change it.
      result(
        FlutterError(code: ask ? "deniedForever" : "denied", message: nil, details: nil))
    default:
      waiting.append(result)
      start()
    }
  }

  private func start() {
    if running { return }
    if let last = manager.location, -last.timestamp.timeIntervalSinceNow <= Self.recent,
      last.horizontalAccuracy >= 0, last.horizontalAccuracy <= Self.coarse
    {
      return finish(last, "notFound")
    }
    running = true
    best = nil
    manager.startUpdatingLocation()
    wait(Self.timeout)
  }

  private func wait(_ time: TimeInterval) {
    timer?.invalidate()
    timer = Timer.scheduledTimer(withTimeInterval: time, repeats: false) { [weak self] _ in
      self?.finish(self?.best, "notFound")
    }
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    if waiting.isEmpty || manager.authorizationStatus == .notDetermined { return }
    if permitted { start() } else { finish(nil, "deniedForever") }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    guard running, let location = locations.last, location.horizontalAccuracy >= 0 else { return }
    let first = best == nil
    if first || location.horizontalAccuracy < best!.horizontalAccuracy { best = location }
    if location.horizontalAccuracy <= Self.good {
      finish(best, "notFound")
    } else if first {
      // A short wait for a better one.
      wait(Self.better)
    }
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    guard running, (error as? CLError)?.code != .locationUnknown else { return }
    let off = (error as? CLError)?.code == .denied
    finish(best, off ? "off" : "notFound")
  }

  private func finish(_ location: CLLocation?, _ failure: String) {
    timer?.invalidate()
    timer = nil
    if running { manager.stopUpdatingLocation() }
    running = false
    best = nil
    let results = waiting
    waiting = []
    for result in results {
      guard let location else {
        result(FlutterError(code: failure, message: nil, details: nil))
        continue
      }
      result([
        "latitude": location.coordinate.latitude,
        "longitude": location.coordinate.longitude,
        "altitude": location.verticalAccuracy >= 0 ? location.altitude as Any : NSNull(),
      ])
    }
  }
}
