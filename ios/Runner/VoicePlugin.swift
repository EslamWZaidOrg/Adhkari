import AVFoundation
import Flutter
import UIKit

/// The iPhone side of lib/features/reminders/voice/voice_channel.dart. The sound
/// of a phrase is a bundled recording of a person (voice_<key>.caf), else the
/// Arabic voice of the phone rendered once into Library/Sounds, where the system
/// looks for the sounds of notifications. Nothing is sent anywhere.
final class VoicePlugin: NSObject, FlutterPlugin, AVAudioPlayerDelegate,
  AVSpeechSynthesizerDelegate
{
  /// A notification sound must be shorter than 30 seconds; no phrase comes near.
  private static let timeout: TimeInterval = 10

  private let speaker = AVSpeechSynthesizer()
  /// Kept while it writes, or it stops without a word.
  private var writer: AVSpeechSynthesizer?
  private var player: AVAudioPlayer?
  private var channel: FlutterMethodChannel?
  private var queue: [() -> Void] = []
  private var busy = false

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = VoicePlugin()
    let channel = FlutterMethodChannel(
      name: "adhkari/voice", binaryMessenger: registrar.messenger())
    instance.channel = channel
    instance.speaker.delegate = instance
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let values = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "state":
      result(["arabic": arabicVoice() != nil])
    case "prepare":
      let items = values["items"] as? [[String: String]] ?? []
      prepare(items[...], [:], result)
    case "preview":
      preview(values, result)
    case "stopPreview":
      stopPreview()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// The best Arabic voice that is on the phone.
  private func arabicVoice() -> AVSpeechSynthesisVoice? {
    AVSpeechSynthesisVoice.speechVoices()
      .filter { $0.language.hasPrefix("ar") }
      .max { $0.quality.rawValue < $1.quality.rawValue }
  }

  private var soundsFolder: URL? {
    FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first?
      .appendingPathComponent("Sounds", isDirectory: true)
  }

  /// The same text gives the same name from one start to the next (FNV-1a).
  private func fileName(_ key: String, _ text: String) -> String {
    var hash: UInt32 = 0x811c_9dc5
    for byte in text.utf8 {
      hash = (hash ^ UInt32(byte)) &* 0x0100_0193
    }
    return "voice_\(key)-\(String(hash, radix: 16)).caf"
  }

  /// The name of the sound file of a phrase, if there is one already.
  private func existing(_ key: String, _ text: String) -> (name: String, url: URL)? {
    if let url = Bundle.main.url(forResource: "voice_\(key)", withExtension: "caf") {
      return ("voice_\(key).caf", url)
    }
    let name = fileName(key, text)
    guard let url = soundsFolder?.appendingPathComponent(name),
      FileManager.default.fileExists(atPath: url.path)
    else { return nil }
    return (name, url)
  }

  private func prepare(
    _ items: ArraySlice<[String: String]>, _ done: [String: String],
    _ result: @escaping FlutterResult
  ) {
    guard let item = items.first else { return result(done) }
    let key = item["key"] ?? ""
    render(key, item["text"] ?? "") { [weak self] file in
      var next = done
      if let file { next[key] = file.name }
      self?.prepare(items.dropFirst(), next, result)
    }
  }

  /// One file is written at a time.
  private func render(
    _ key: String, _ text: String, _ done: @escaping ((name: String, url: URL)?) -> Void
  ) {
    queue.append { [weak self] in
      guard let self else { return }
      self.write(key, text) { file in
        done(file)
        self.busy = false
        self.startNext()
      }
    }
    startNext()
  }

  private func startNext() {
    guard !busy, !queue.isEmpty else { return }
    busy = true
    queue.removeFirst()()
  }

  private func write(
    _ key: String, _ text: String, _ done: @escaping ((name: String, url: URL)?) -> Void
  ) {
    if let found = existing(key, text) { return done(found) }
    guard !key.isEmpty, !text.isEmpty, let voice = arabicVoice(), let folder = soundsFolder
    else { return done(nil) }
    let manager = FileManager.default
    try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
    let name = fileName(key, text)
    let target = folder.appendingPathComponent(name)
    // Written aside and moved, so that a half file is never played.
    let part = folder.appendingPathComponent("part-" + name)
    try? manager.removeItem(at: part)

    let utterance = AVSpeechUtterance(string: text)
    utterance.voice = voice
    let synthesizer = AVSpeechSynthesizer()
    writer = synthesizer

    var file: AVAudioFile?
    var failed = false
    var finished = false
    // Called on the main thread only.
    let finish = { [weak self] (complete: Bool) -> Void in
      guard !finished else { return }
      finished = true
      // Closing the file writes its header.
      let written = file != nil
      file = nil
      self?.writer = nil
      if complete, written, (try? manager.moveItem(at: part, to: target)) != nil {
        done((name, target))
      } else {
        try? manager.removeItem(at: part)
        done(nil)
      }
    }
    synthesizer.write(utterance) { buffer in
      DispatchQueue.main.async {
        guard !finished, let pcm = buffer as? AVAudioPCMBuffer else { return }
        // An empty buffer ends it.
        if pcm.frameLength == 0 { return finish(!failed) }
        do {
          if file == nil {
            file = try AVAudioFile(
              forWriting: part,
              settings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: pcm.format.sampleRate,
                AVNumberOfChannelsKey: pcm.format.channelCount,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false,
              ],
              commonFormat: pcm.format.commonFormat,
              interleaved: pcm.format.isInterleaved)
          }
          try file?.write(from: pcm)
        } catch {
          failed = true
        }
      }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + Self.timeout) { finish(false) }
  }

  private func preview(_ values: [String: Any], _ result: @escaping FlutterResult) {
    let key = values["key"] as? String ?? ""
    let text = values["text"] as? String ?? ""
    let volume = Float(values["volume"] as? Double ?? 1)
    stopPreview()
    let session = AVAudioSession.sharedInstance()
    // Asked for by a tap: heard also with the silent switch on.
    try? session.setCategory(.playback, options: .duckOthers)
    try? session.setActive(true)
    render(key, text) { [weak self] file in
      guard let self else { return result(false) }
      if let file, let player = try? AVAudioPlayer(contentsOf: file.url) {
        player.volume = volume
        player.delegate = self
        self.player = player
        return result(player.play())
      }
      guard let voice = self.arabicVoice(), !text.isEmpty else { return result(false) }
      let utterance = AVSpeechUtterance(string: text)
      utterance.voice = voice
      utterance.volume = volume
      self.speaker.speak(utterance)
      result(true)
    }
  }

  private func stopPreview() {
    player?.stop()
    player = nil
    speaker.stopSpeaking(at: .immediate)
  }

  func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    channel?.invokeMethod("previewDone", arguments: nil)
  }

  func speechSynthesizer(
    _ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance
  ) {
    channel?.invokeMethod("previewDone", arguments: nil)
  }
}
