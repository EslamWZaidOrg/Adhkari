import AVFoundation
import Flutter

/// The iPhone side of lib/core/audio.dart. AVPlayer and not AVAudioPlayer,
/// which cannot play from an address on the web.
final class AudioPlugin: NSObject, FlutterPlugin {
  private var channel: FlutterMethodChannel?
  private var registrar: FlutterPluginRegistrar?
  private var player: AVPlayer?
  private var token = 0
  private var observers: [NSObjectProtocol] = []
  private var loading: NSKeyValueObservation?

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = AudioPlugin()
    let channel = FlutterMethodChannel(
      name: "adhkari/audio", binaryMessenger: registrar.messenger())
    instance.channel = channel
    instance.registrar = registrar
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "play":
      result(play(call.arguments as? [String: Any] ?? [:]))
    case "pause":
      player?.pause()
      result(nil)
    case "resume":
      activate()
      player?.play()
      result(nil)
    case "seek":
      let ms = call.arguments as? Int ?? 0
      player?.seek(to: CMTime(value: CMTimeValue(ms), timescale: 1000))
      result(nil)
    case "stop":
      release()
      result(nil)
    case "position":
      result(milliseconds(player?.currentTime()))
    case "duration":
      result(milliseconds(player?.currentItem?.duration))
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func milliseconds(_ time: CMTime?) -> Int? {
    guard let time, time.isNumeric else { return nil }
    return Int(time.seconds * 1000)
  }

  private func url(kind: String, value: String) -> URL? {
    switch kind {
    case "bundled":
      return Bundle.main.url(forResource: value, withExtension: "m4a")
    case "asset":
      guard let key = registrar?.lookupKey(forAsset: value),
        let path = Bundle.main.path(forResource: key, ofType: nil)
      else { return nil }
      return URL(fileURLWithPath: path)
    case "file":
      return URL(fileURLWithPath: value)
    case "url":
      guard let url = URL(string: value), url.scheme == "https" else { return nil }
      return url
    default:
      return nil
    }
  }

  private func play(_ values: [String: Any]) -> Bool {
    release()
    guard
      let kind = values["kind"] as? String,
      let value = values["value"] as? String,
      let url = url(kind: kind, value: value)
    else { return false }
    token = values["token"] as? Int ?? 0
    let item = AVPlayerItem(url: url)
    let next = AVPlayer(playerItem: item)
    next.volume = Float(values["volume"] as? Double ?? 1)
    let position = values["position"] as? Int ?? 0
    if position > 0 {
      next.seek(to: CMTime(value: CMTimeValue(position), timescale: 1000))
    }
    player = next
    observe(item)
    activate()
    next.play()
    return true
  }

  private func observe(_ item: AVPlayerItem) {
    let center = NotificationCenter.default
    observers = [
      center.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) {
        [weak self] _ in self?.end("completed")
      },
      center.addObserver(
        forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main
      ) { [weak self] _ in self?.end("failed") },
      // A call or another app took over.
      center.addObserver(
        forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
      ) { [weak self] note in
        let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
        if type == AVAudioSession.InterruptionType.began.rawValue {
          self?.player?.pause()
          self?.send("paused")
        }
      },
    ]
    loading = item.observe(\.status) { [weak self] item, _ in
      guard item.status == .failed else { return }
      DispatchQueue.main.async { self?.end("failed") }
    }
  }

  private func send(_ state: String) {
    channel?.invokeMethod("state", arguments: ["token": token, "state": state])
  }

  private func end(_ state: String) {
    release()
    send(state)
  }

  /// Heard with the side switch on silent too: the user asked to listen.
  private func activate() {
    let session = AVAudioSession.sharedInstance()
    try? session.setCategory(.playback)
    try? session.setActive(true)
  }

  private func release() {
    guard player != nil else { return }
    for observer in observers {
      NotificationCenter.default.removeObserver(observer)
    }
    observers = []
    loading = nil
    player?.pause()
    player = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }
}
