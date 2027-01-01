import AVFoundation
import Flutter
import MediaPlayer
import UIKit

/// The iPhone side of lib/core/audio.dart. AVPlayer and not AVAudioPlayer,
/// which cannot play from an address on the web.
final class AudioPlugin: NSObject, FlutterPlugin {
  private var channel: FlutterMethodChannel?
  private var registrar: FlutterPluginRegistrar?
  private var player: AVPlayer?
  private var token = 0
  private var observers: [NSObjectProtocol] = []
  private var loading: NSKeyValueObservation?
  private var speed: Float = 1

  /// A recitation is there, with controls on the lock screen: the audio session
  /// stays between two surahs, or the app would be put to sleep in the gap.
  private var hasMedia = false
  private var shown: [String: Any]?
  private var gap = UIBackgroundTaskIdentifier.invalid
  private var lasting: [NSObjectProtocol] = []

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = AudioPlugin()
    let channel = FlutterMethodChannel(
      name: "adhkari/audio", binaryMessenger: registrar.messenger())
    instance.channel = channel
    instance.registrar = registrar
    registrar.addMethodCallDelegate(instance, channel: channel)
    instance.listenForCommands()
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "play":
      result(play(call.arguments as? [String: Any] ?? [:]))
    case "pause":
      player?.pause()
      refresh()
      result(nil)
    case "resume":
      activate()
      // A rate, unlike playImmediately, still waits for enough to be there.
      player?.rate = speed
      refresh()
      result(nil)
    case "speed":
      speed = Float(call.arguments as? Double ?? 1)
      // Setting the rate of a paused player would start it.
      if let player, player.rate != 0 { player.rate = speed }
      refresh()
      result(nil)
    case "volume":
      player?.volume = Float(call.arguments as? Double ?? 1)
      result(nil)
    case "media":
      show(call.arguments as? [String: Any])
      result(nil)
    case "seek":
      let ms = call.arguments as? Int ?? 0
      // Exactly there: a verse begins at its own millisecond.
      player?.seek(
        to: CMTime(value: CMTimeValue(ms), timescale: 1000),
        toleranceBefore: .zero, toleranceAfter: .zero
      ) { [weak self] _ in DispatchQueue.main.async { self?.refresh() } }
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
      next.seek(
        to: CMTime(value: CMTimeValue(position), timescale: 1000),
        toleranceBefore: .zero, toleranceAfter: .zero)
    }
    speed = Float(values["speed"] as? Double ?? 1)
    player = next
    observe(item)
    // Keeps the pitch of the voice at other speeds.
    item.audioTimePitchAlgorithm = .timeDomain
    activate()
    next.rate = speed
    endGap()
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
      let status = item.status
      DispatchQueue.main.async {
        if status == .failed { self?.end("failed") }
        // Only now are the position and the length known.
        if status == .readyToPlay { self?.refresh() }
      }
    }
  }

  private func send(_ state: String) {
    channel?.invokeMethod("state", arguments: ["token": token, "state": state])
  }

  private func end(_ state: String) {
    // Time to ask for the next surah before the app is put to sleep.
    if hasMedia { beginGap() }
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
    if !hasMedia { deactivate() }
  }

  private func deactivate() {
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }

  private func beginGap() {
    endGap()
    gap = UIApplication.shared.beginBackgroundTask { [weak self] in self?.endGap() }
  }

  private func endGap() {
    guard gap != .invalid else { return }
    UIApplication.shared.endBackgroundTask(gap)
    gap = .invalid
  }

  // MARK: The lock screen and the control center

  private func command(_ name: String) {
    channel?.invokeMethod("command", arguments: name)
  }

  private func listenForCommands() {
    let commands = MPRemoteCommandCenter.shared()
    let all: [(MPRemoteCommand, String)] = [
      (commands.playCommand, "play"),
      (commands.pauseCommand, "pause"),
      (commands.nextTrackCommand, "next"),
      (commands.previousTrackCommand, "previous"),
      (commands.stopCommand, "stop"),
    ]
    for (button, name) in all {
      button.isEnabled = false
      button.addTarget { [weak self] _ in
        self?.command(name)
        return .success
      }
    }
    commands.changePlaybackPositionCommand.isEnabled = false
    commands.changePlaybackPositionCommand.addTarget { [weak self] event in
      guard let event = event as? MPChangePlaybackPositionCommandEvent else {
        return .commandFailed
      }
      self?.channel?.invokeMethod("seekTo", arguments: Int(event.positionTime * 1000))
      return .success
    }
    commands.togglePlayPauseCommand.isEnabled = false
    commands.togglePlayPauseCommand.addTarget { [weak self] _ in
      self?.command((self?.player?.rate ?? 0) == 0 ? "play" : "pause")
      return .success
    }
    // Headphones pulled out must not put the sound on the speaker.
    lasting = [
      NotificationCenter.default.addObserver(
        forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
      ) { [weak self] note in
        let reason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
        guard reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue,
          let self, self.player != nil
        else { return }
        self.player?.pause()
        self.send("paused")
      }
    ]
  }

  private func show(_ values: [String: Any]?) {
    hasMedia = values != nil
    let commands = MPRemoteCommandCenter.shared()
    for button in [
      commands.playCommand, commands.pauseCommand, commands.togglePlayPauseCommand,
      commands.nextTrackCommand, commands.previousTrackCommand, commands.stopCommand,
    ] {
      button.isEnabled = hasMedia
    }
    commands.changePlaybackPositionCommand.isEnabled = hasMedia
    shown = values
    guard values != nil else {
      MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
      endGap()
      if player == nil { deactivate() }
      return
    }
    refresh()
  }

  /// The system counts on from the position and the rate by itself, so this is
  /// called only when one of them changes.
  private func refresh() {
    guard let values = shown else { return }
    let ready = player?.currentItem?.status == .readyToPlay
    var info: [String: Any] = [
      MPMediaItemPropertyTitle: values["title"] as? String ?? "",
      MPMediaItemPropertyArtist: values["subtitle"] as? String ?? "",
      MPNowPlayingInfoPropertyPlaybackRate:
        ready && values["playing"] as? Bool == true ? speed : 0,
    ]
    // Nothing is said of what is not known yet: no false 0:00.
    if ready, let time = milliseconds(player?.currentTime()) {
      info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = Double(time) / 1000
    }
    var length = milliseconds(player?.currentItem?.duration)
    if (length ?? 0) <= 0 { length = values["duration"] as? Int }
    if let length, length > 0 {
      info[MPMediaItemPropertyPlaybackDuration] = Double(length) / 1000
    }
    MPNowPlayingInfoCenter.default().nowPlayingInfo = info
  }
}
