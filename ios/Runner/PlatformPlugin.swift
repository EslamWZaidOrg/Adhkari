import Flutter
import Photos
import PhotosUI
import UIKit
import UniformTypeIdentifiers
import UserNotifications

/// The iPhone side of lib/core/platform.dart, and of the marks of the planned
/// notifications (lib/features/reminders/planned_alarms.dart).
///
/// What an iPhone does not allow is left unimplemented on purpose: the volume
/// buttons, the battery settings and other apps' icons.
final class PlatformPlugin: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate,
  UIDocumentPickerDelegate, PHPickerViewControllerDelegate
{
  private static let marksKey = "planned_alarms"
  private static let maxFileBytes = 10 * 1024 * 1024

  private var channel: FlutterMethodChannel?
  /// A link that opened the app, until Dart takes it.
  private var incoming: String?
  private var fileResult: FlutterResult?
  private var picking: Picking = .open
  private var pictureResult: FlutterResult?

  private enum Picking { case open, save }

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = PlatformPlugin()
    let channel = FlutterMethodChannel(
      name: "adhkari/platform", binaryMessenger: registrar.messenger())
    instance.channel = channel
    registrar.addMethodCallDelegate(instance, channel: channel)
    let alarms = FlutterMethodChannel(
      name: "adhkari/alarms", binaryMessenger: registrar.messenger())
    alarms.setMethodCallHandler { call, result in instance.alarms(call, result) }
    registrar.addSceneDelegate(instance)
  }

  // MARK: Links

  func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    take(connectionOptions?.urlContexts)
  }

  func scene(_ scene: UIScene, openURLContexts urlContexts: Set<UIOpenURLContext>) -> Bool {
    take(urlContexts)
  }

  /// Only a wird or a khatma of someone else; the links of the widget are the
  /// widget plugin's.
  private func take(_ contexts: Set<UIOpenURLContext>?) -> Bool {
    guard let url = contexts?.first(where: { $0.url.scheme == "adhkari" && ["wird", "khatma"].contains($0.url.host) })?
      .url
    else { return false }
    incoming = url.absoluteString
    channel?.invokeMethod("incoming", arguments: nil)
    return true
  }

  // MARK: Calls

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let values = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "takeIncoming":
      result(incoming)
      incoming = nil
    case "vibrate":
      let strong = call.arguments as? Bool ?? false
      UIImpactFeedbackGenerator(style: strong ? .heavy : .light).impactOccurred()
      result(nil)
    case "keepScreenOn":
      UIApplication.shared.isIdleTimerDisabled = call.arguments as? Bool ?? false
      result(nil)
    case "composeEmail":
      composeEmail(values, result)
    case "shareText":
      result(share([call.arguments as? String ?? ""]))
    case "libraryDir":
      result(privateDir("library"))
    case "recitationsDir":
      result(privateDir("recitations"))
    case "shareImages":
      shareImages(values, result)
    case "installedPackages":
      result([String]())
    case "appIcon":
      result(nil)
    case "installSource":
      // "sandboxReceipt" for TestFlight, "receipt" for the App Store.
      result(Bundle.main.appStoreReceiptURL?.lastPathComponent)
    case "saveImage":
      saveImage(values, result)
    case "openLink":
      open(URL(string: call.arguments as? String ?? ""), result)
    case "saveFile":
      saveFile(values, result)
    case "openFile":
      openFile(result)
    case "pickPicture":
      pickPicture(result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: A picture for the library

  /// The system picker: the app sees only the one picture chosen, and needs no
  /// permission.
  private func pickPicture(_ result: @escaping FlutterResult) {
    guard let from = top() else { return result(nil) }
    pictureResult?(nil)
    pictureResult = result
    var configuration = PHPickerConfiguration()
    configuration.filter = .images
    configuration.selectionLimit = 1
    let picker = PHPickerViewController(configuration: configuration)
    picker.delegate = self
    from.present(picker, animated: true)
  }

  func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
    picker.dismiss(animated: true)
    guard let result = pictureResult else { return }
    pictureResult = nil
    // Nothing chosen is nil; something chosen that is no picture is said.
    guard let provider = results.first?.itemProvider else { return result(nil) }
    guard provider.canLoadObject(ofClass: UIImage.self) else {
      return result(FlutterError(code: "picture", message: "Not a usable picture", details: nil))
    }
    provider.loadObject(ofClass: UIImage.self) { object, _ in
      let data = (object as? UIImage).flatMap(PlatformPlugin.shrink)
      DispatchQueue.main.async {
        if let data {
          result(FlutterStandardTypedData(bytes: data))
        } else {
          result(FlutterError(code: "picture", message: "Not a usable picture", details: nil))
        }
      }
    }
  }

  /// Drawn anew: upright, smaller, and without the place and the camera.
  private static func shrink(_ image: UIImage) -> Data? {
    let longest = max(image.size.width, image.size.height)
    guard longest > 0 else { return nil }
    let scale = min(1, 1600 / longest)
    let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    let drawn = UIGraphicsImageRenderer(size: size, format: format).image { context in
      UIColor.white.setFill()
      context.fill(CGRect(origin: .zero, size: size))
      image.draw(in: CGRect(origin: .zero, size: size))
    }
    var quality: CGFloat = 0.88
    var data = drawn.jpegData(compressionQuality: quality)
    while let current = data, current.count > 1_400_000, quality > 0.48 {
      quality -= 0.1
      data = drawn.jpegData(compressionQuality: quality)
    }
    return data
  }

  private func open(_ url: URL?, _ result: @escaping FlutterResult) {
    guard let url else { return result(false) }
    UIApplication.shared.open(url, options: [:]) { result($0) }
  }

  private func composeEmail(_ values: [String: Any], _ result: @escaping FlutterResult) {
    var parts = URLComponents()
    parts.scheme = "mailto"
    parts.path = values["to"] as? String ?? ""
    parts.queryItems = [
      URLQueryItem(name: "subject", value: values["subject"] as? String),
      URLQueryItem(name: "body", value: values["body"] as? String),
    ]
    open(parts.url, result)
  }

  private func top() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    var controller = scenes.flatMap(\.windows).first(where: \.isKeyWindow)?.rootViewController
    while let presented = controller?.presentedViewController { controller = presented }
    return controller
  }

  private func share(_ items: [Any]) -> Bool {
    guard let from = top() else { return false }
    let sheet = UIActivityViewController(activityItems: items, applicationActivities: nil)
    sheet.popoverPresentationController?.sourceView = from.view
    from.present(sheet, animated: true)
    return true
  }

  private func shareImages(_ values: [String: Any], _ result: FlutterResult) {
    // An iPhone cannot hand pictures to one app that the caller names.
    if values["package"] as? String != nil { return result("notInstalled") }
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("share")
    do {
      try? FileManager.default.removeItem(at: folder)
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      var items: [Any] = []
      let now = Int(Date().timeIntervalSince1970)
      for (index, data) in (values["images"] as? [FlutterStandardTypedData] ?? []).enumerated() {
        let file = folder.appendingPathComponent("adhkari-\(now)-\(index + 1).png")
        try data.data.write(to: file)
        items.append(file)
      }
      if items.isEmpty { return result("failed") }
      if let text = values["text"] as? String { items.append(text) }
      result(share(items) ? "opened" : "failed")
    } catch {
      result("failed")
    }
  }

  /// Asks only to add pictures, never to read them.
  private func saveImage(_ values: [String: Any], _ result: @escaping FlutterResult) {
    guard let bytes = (values["bytes"] as? FlutterStandardTypedData)?.data else {
      return result("failed")
    }
    PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
      guard status == .authorized || status == .limited else {
        return DispatchQueue.main.async { result("failed") }
      }
      PHPhotoLibrary.shared().performChanges({
        PHAssetCreationRequest.forAsset().addResource(with: .photo, data: bytes, options: nil)
      }) { saved, _ in
        DispatchQueue.main.async { result(saved ? "saved" : "failed") }
      }
    }
  }

  // MARK: Files

  private func saveFile(_ values: [String: Any], _ result: @escaping FlutterResult) {
    let name = (values["name"] as? String ?? "adhkari.json") as NSString
    let file = FileManager.default.temporaryDirectory.appendingPathComponent(name.lastPathComponent)
    do {
      try Data((values["content"] as? String ?? "").utf8).write(to: file)
    } catch {
      return result(FlutterError(code: "file", message: error.localizedDescription, details: nil))
    }
    pick(UIDocumentPickerViewController(forExporting: [file], asCopy: true), .save, result)
  }

  private func openFile(_ result: @escaping FlutterResult) {
    pick(
      UIDocumentPickerViewController(forOpeningContentTypes: [.json, .text, .data], asCopy: true),
      .open, result)
  }

  private func pick(
    _ picker: UIDocumentPickerViewController, _ kind: Picking, _ result: @escaping FlutterResult
  ) {
    if fileResult != nil {
      return result(FlutterError(code: "busy", message: "A file picker is already open", details: nil))
    }
    guard let from = top() else {
      return result(FlutterError(code: "no_picker", message: nil, details: nil))
    }
    fileResult = result
    picking = kind
    picker.delegate = self
    // A swipe down must answer too.
    picker.isModalInPresentation = true
    from.present(picker, animated: true)
  }

  func documentPicker(
    _ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]
  ) {
    guard let result = fileResult else { return }
    fileResult = nil
    if picking == .save { return result(true) }
    guard let url = urls.first else { return result(nil) }
    do {
      let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
      if size > Self.maxFileBytes {
        return result(FlutterError(code: "file", message: "File is too large", details: nil))
      }
      result(String(decoding: try Data(contentsOf: url), as: UTF8.self))
    } catch {
      result(FlutterError(code: "file", message: error.localizedDescription, details: nil))
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    guard let result = fileResult else { return }
    fileResult = nil
    result(picking == .save ? false : nil)
  }

  // MARK: Folders and notification marks

  /// What the library and the recitations keep is fetched again when needed:
  /// never backed up.
  private func privateDir(_ name: String) -> String? {
    guard
      var folder = FileManager.default.urls(
        for: .applicationSupportDirectory, in: .userDomainMask
      ).first?.appendingPathComponent(name, isDirectory: true)
    else { return nil }
    do {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      try folder.setResourceValues(values)
    } catch {
      return nil
    }
    return folder.path
  }

  /// A remembered mark counts only while its notification is still waiting.
  private func alarms(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "load":
      let marks =
        UserDefaults.standard.dictionary(forKey: Self.marksKey) as? [String: String] ?? [:]
      UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
        let waiting = Set(requests.map(\.identifier))
        DispatchQueue.main.async { result(marks.filter { waiting.contains($0.key) }) }
      }
    case "save":
      UserDefaults.standard.set(call.arguments as? [String: String] ?? [:], forKey: Self.marksKey)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
