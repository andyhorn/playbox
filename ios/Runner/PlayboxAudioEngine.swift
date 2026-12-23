import AVFoundation

/// One `AVAudioEngine` for every non-voice sound: pooled one-shot effects with
/// per-play pitch variation, plus two looping ambient slots that cross-fade.
///
/// Decoded `AVAudioPCMBuffer`s are cached by asset path so repeated plays are
/// instant. Call every method on the main thread.
final class PlayboxAudioEngine {
  private static let sampleRate: Double = 22050
  private static let sfxVoiceCount = 12
  private static let minRetriggerSeconds: TimeInterval = 0.03
  private static let ambientFadeSeconds: TimeInterval = 1.2
  private static let volumeRampSeconds: TimeInterval = 0.3
  private static let fadeTickSeconds: TimeInterval = 1.0 / 30.0

  private final class SfxVoice {
    let player = AVAudioPlayerNode()
    let varispeed = AVAudioUnitVarispeed()
    var busy = false
    var generation = 0
  }

  private struct Fade {
    let from: Float
    let to: Float
    let start: TimeInterval
    let duration: TimeInterval
    let stopWhenDone: Bool
  }

  private final class AmbientSlot {
    let player = AVAudioPlayerNode()
    var asset: String?
    var isPlaying = false
    var fade: Fade?
  }

  private let engine = AVAudioEngine()
  private let format: AVAudioFormat
  private let resolve: (String) -> URL?
  private var buffers: [String: AVAudioPCMBuffer] = [:]
  private var lastPlayedAt: [String: TimeInterval] = [:]
  private let sfxVoices: [SfxVoice]
  private var nextStolenVoice = 0
  private let ambientSlots: [AmbientSlot]
  private var activeAmbient: Int?
  private var fadeTimer: Timer?
  private var observers: [NSObjectProtocol] = []

  init(resolve: @escaping (String) -> URL?) {
    self.resolve = resolve
    format = AVAudioFormat(
      standardFormatWithSampleRate: PlayboxAudioEngine.sampleRate,
      channels: 1
    )!
    sfxVoices = (0..<PlayboxAudioEngine.sfxVoiceCount).map { _ in SfxVoice() }
    ambientSlots = [AmbientSlot(), AmbientSlot()]

    for voice in sfxVoices {
      engine.attach(voice.player)
      engine.attach(voice.varispeed)
      engine.connect(voice.player, to: voice.varispeed, format: format)
      engine.connect(voice.varispeed, to: engine.mainMixerNode, format: format)
    }
    for slot in ambientSlots {
      engine.attach(slot.player)
      engine.connect(slot.player, to: engine.mainMixerNode, format: format)
    }
    engine.prepare()

    let center = NotificationCenter.default
    observers.append(center.addObserver(
      forName: .AVAudioEngineConfigurationChange,
      object: engine,
      queue: .main
    ) { [weak self] _ in self?.recoverEngine() })
    observers.append(center.addObserver(
      forName: AVAudioSession.interruptionNotification,
      object: nil,
      queue: .main
    ) { [weak self] note in
      let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
      if raw == AVAudioSession.InterruptionType.ended.rawValue {
        self?.recoverEngine()
      }
    })
  }

  deinit {
    observers.forEach { NotificationCenter.default.removeObserver($0) }
    fadeTimer?.invalidate()
  }

  // MARK: One-shot effects

  func play(asset: String, volume: Float, rate: Float) {
    let now = CACurrentMediaTime()
    if let previous = lastPlayedAt[asset], now - previous < PlayboxAudioEngine.minRetriggerSeconds {
      return
    }
    guard let buffer = buffer(for: asset), startEngine() else { return }
    lastPlayedAt[asset] = now
    let voice = acquireVoice()
    voice.generation += 1
    let generation = voice.generation
    voice.busy = true
    voice.varispeed.rate = max(0.5, min(2.0, rate))
    voice.player.volume = max(0, min(1, volume))
    // Use .interrupts instead of calling stop() on a stolen node so we never
    // block the main thread waiting on the audio render thread or trip the
    // "player did not see an IO cycle" exception on rapid multi-touch bursts.
    voice.player.scheduleBuffer(
      buffer,
      at: nil,
      options: .interrupts,
      completionCallbackType: .dataPlayedBack
    ) { [weak voice] _ in
      DispatchQueue.main.async {
        if let voice = voice, voice.generation == generation {
          voice.busy = false
        }
      }
    }
    if !voice.player.isPlaying {
      voice.player.play()
    }
  }

  private func acquireVoice() -> SfxVoice {
    if let free = sfxVoices.first(where: { !$0.busy }) {
      return free
    }
    let stolen = sfxVoices[nextStolenVoice]
    nextStolenVoice = (nextStolenVoice + 1) % sfxVoices.count
    return stolen
  }

  // MARK: Ambient beds

  func playAmbient(asset: String, volume: Float) {
    let target = max(0, min(1, volume))
    let fadeSeconds = PlayboxAudioEngine.ambientFadeSeconds

    if let existing = ambientSlots.firstIndex(where: { $0.isPlaying && $0.asset == asset }) {
      let alreadyAudible = activeAmbient == existing
        && ambientSlots[existing].fade?.stopWhenDone != true
      if let active = activeAmbient, active != existing {
        fade(slot: active, to: 0, seconds: fadeSeconds, stopWhenDone: true)
      }
      activeAmbient = existing
      fade(
        slot: existing,
        to: target,
        seconds: alreadyAudible ? PlayboxAudioEngine.volumeRampSeconds : fadeSeconds,
        stopWhenDone: false
      )
      return
    }
    guard let buffer = buffer(for: asset), startEngine() else { return }

    if let active = activeAmbient {
      fade(slot: active, to: 0, seconds: fadeSeconds, stopWhenDone: true)
    }
    let next = ambientSlots.firstIndex(where: { !$0.isPlaying })
      ?? (activeAmbient == 0 ? 1 : 0)
    let slot = ambientSlots[next]
    slot.player.stop()
    slot.fade = nil
    slot.player.volume = 0
    slot.player.scheduleBuffer(buffer, at: nil, options: .loops, completionHandler: nil)
    slot.player.play()
    slot.asset = asset
    slot.isPlaying = true
    activeAmbient = next
    fade(slot: next, to: target, seconds: fadeSeconds, stopWhenDone: false)
  }

  func setAmbientVolume(_ volume: Float) {
    guard let active = activeAmbient else { return }
    fade(
      slot: active,
      to: max(0, min(1, volume)),
      seconds: PlayboxAudioEngine.volumeRampSeconds,
      stopWhenDone: false
    )
  }

  func stopAmbient() {
    guard let active = activeAmbient else { return }
    activeAmbient = nil
    fade(slot: active, to: 0, seconds: PlayboxAudioEngine.ambientFadeSeconds, stopWhenDone: true)
  }

  private func fade(slot index: Int, to target: Float, seconds: TimeInterval, stopWhenDone: Bool) {
    let slot = ambientSlots[index]
    slot.fade = Fade(
      from: slot.player.volume,
      to: target,
      start: CACurrentMediaTime(),
      duration: seconds,
      stopWhenDone: stopWhenDone
    )
    if fadeTimer == nil {
      let timer = Timer(timeInterval: PlayboxAudioEngine.fadeTickSeconds, repeats: true) { [weak self] _ in
        self?.tickFades()
      }
      RunLoop.main.add(timer, forMode: .common)
      fadeTimer = timer
    }
  }

  private func tickFades() {
    let now = CACurrentMediaTime()
    var anyActive = false
    for slot in ambientSlots {
      guard let fade = slot.fade else { continue }
      let progress = fade.duration > 0 ? min(1, (now - fade.start) / fade.duration) : 1
      let eased = Float(progress * progress * (3 - 2 * progress))
      slot.player.volume = fade.from + (fade.to - fade.from) * eased
      if progress >= 1 {
        slot.fade = nil
        if fade.stopWhenDone {
          slot.player.stop()
          slot.isPlaying = false
          slot.asset = nil
        }
      } else {
        anyActive = true
      }
    }
    if !anyActive {
      fadeTimer?.invalidate()
      fadeTimer = nil
    }
  }

  // MARK: Engine lifecycle

  @discardableResult
  private func startEngine() -> Bool {
    if engine.isRunning { return true }
    do {
      try engine.start()
      return true
    } catch {
      return false
    }
  }

  /// Player nodes go silent after a route change or an interruption; restart the
  /// engine and re-loop whichever bed was meant to be playing.
  private func recoverEngine() {
    for voice in sfxVoices {
      voice.busy = false
    }
    lastPlayedAt.removeAll()
    guard startEngine() else { return }
    for (index, slot) in ambientSlots.enumerated() where slot.isPlaying {
      guard let asset = slot.asset, let buffer = buffer(for: asset) else { continue }
      slot.player.stop()
      slot.player.scheduleBuffer(buffer, at: nil, options: .loops, completionHandler: nil)
      slot.player.play()
      if index != activeAmbient && slot.fade == nil {
        slot.player.stop()
        slot.isPlaying = false
        slot.asset = nil
      }
    }
  }

  // MARK: Buffers

  private func buffer(for asset: String) -> AVAudioPCMBuffer? {
    if let cached = buffers[asset] { return cached }
    guard let url = resolve(asset), let decoded = decode(url: url) else { return nil }
    buffers[asset] = decoded
    return decoded
  }

  private func decode(url: URL) -> AVAudioPCMBuffer? {
    guard let file = try? AVAudioFile(forReading: url) else { return nil }
    let source = file.processingFormat
    guard
      file.length > 0,
      let raw = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: AVAudioFrameCount(file.length))
    else { return nil }
    do { try file.read(into: raw) } catch { return nil }

    if source.sampleRate == format.sampleRate && source.channelCount == format.channelCount {
      return raw
    }
    guard let converter = AVAudioConverter(from: source, to: format) else { return nil }
    let ratio = format.sampleRate / source.sampleRate
    let capacity = AVAudioFrameCount(Double(raw.frameLength) * ratio) + 1024
    guard let converted = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else {
      return nil
    }
    var supplied = false
    var error: NSError?
    converter.convert(to: converted, error: &error) { _, status in
      if supplied {
        status.pointee = .endOfStream
        return nil
      }
      supplied = true
      status.pointee = .haveData
      return raw
    }
    return error == nil ? converted : nil
  }
}
