import CoreLocation
import Flutter
import UIKit

/// The iPhone side of lib/core/compass.dart. The iPhone works the heading out
/// itself, so it is sent as the rotation matrix of a phone lying flat that
/// points that way, with no declination left to add.
final class CompassPlugin: NSObject, FlutterPlugin, FlutterStreamHandler, CLLocationManagerDelegate {
  private let manager = CLLocationManager()
  private var events: FlutterEventSink?

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = CompassPlugin()
    instance.manager.delegate = instance
    instance.manager.headingFilter = 1
    instance.manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
    FlutterEventChannel(name: "adhkari/compass", binaryMessenger: registrar.messenger())
      .setStreamHandler(instance)
  }

  func onListen(withArguments arguments: Any?, eventSink: @escaping FlutterEventSink)
    -> FlutterError?
  {
    if !CLLocationManager.headingAvailable() {
      return FlutterError(code: "no_sensor", message: nil, details: nil)
    }
    events = eventSink
    // True north needs the location; the system asks only the first time.
    if manager.authorizationStatus == .notDetermined {
      manager.requestWhenInUseAuthorization()
    }
    begin()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    manager.stopUpdatingHeading()
    manager.stopUpdatingLocation()
    events = nil
    return nil
  }

  private func begin() {
    let status = manager.authorizationStatus
    if status == .authorizedWhenInUse || status == .authorizedAlways {
      manager.startUpdatingLocation()
    }
    manager.startUpdatingHeading()
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    if events != nil { begin() }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {}

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

  func locationManager(_ manager: CLLocationManager, didUpdateHeading heading: CLHeading) {
    guard let events else { return }
    let trueNorth = heading.trueHeading >= 0
    let angle = (trueNorth ? heading.trueHeading : heading.magneticHeading) * .pi / 180
    // Without true north the reading is off by the declination: say so.
    let low = !trueNorth || heading.headingAccuracy < 0 || heading.headingAccuracy > 25
    events([
      "matrix": [cos(angle), sin(angle), 0, -sin(angle), cos(angle), 0, 0, 0, 1],
      "screen": 0,
      "time": Int64(heading.timestamp.timeIntervalSince1970 * 1_000_000_000),
      "declination": 0.0,
      "accuracy": low ? 1 : 3,
      "error": heading.headingAccuracy < 0 ? -1.0 : heading.headingAccuracy * .pi / 180,
      "field": 0.0,
      "expected": 0.0,
      "gyro": true,
    ])
  }

  func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool {
    false
  }
}
