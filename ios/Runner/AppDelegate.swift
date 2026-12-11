import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, AVAudioPlayerDelegate {
  private var audioEngine: PlayboxAudioEngine?
  private var voicePlayer: AVAudioPlayer?
  private var pendingVoiceResult: FlutterResult?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
    try? AVAudioSession.sharedInstance().setActive(true)

    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "PlayboxAudioPlugin") else {
      return
    }
    let audioChannel = FlutterMethodChannel(
      name: "playbox/audio",
      binaryMessenger: registrar.messenger()
    )
    let engine = PlayboxAudioEngine { asset in
      let key = registrar.lookupKey(forAsset: asset)
      guard let path = Bundle.main.path(forResource: key, ofType: nil) else {
        return nil
      }
      return URL(fileURLWithPath: path)
    }
    audioEngine = engine
    audioChannel.setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any]
      let volume = Float((args?["volume"] as? NSNumber)?.doubleValue ?? 1.0)
      switch call.method {
      case "play":
        guard let asset = args?["asset"] as? String else {
          result(FlutterMethodNotImplemented)
          return
        }
        let rate = Float((args?["rate"] as? NSNumber)?.doubleValue ?? 1.0)
        engine.play(asset: asset, volume: volume, rate: rate)
        result(nil)
      case "playAmbient":
        guard let asset = args?["asset"] as? String else {
          result(FlutterMethodNotImplemented)
          return
        }
        engine.playAmbient(asset: asset, volume: volume)
        result(nil)
      case "setAmbientVolume":
        engine.setAmbientVolume(volume)
        result(nil)
      case "stopAmbient":
        engine.stopAmbient()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    let voiceChannel = FlutterMethodChannel(
      name: "playbox/voice",
      binaryMessenger: registrar.messenger()
    )
    voiceChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      switch call.method {
      case "speak":
        guard let args = call.arguments as? [String: Any],
              let sourceType = args["sourceType"] as? String,
              let path = args["path"] as? String else {
          result("unavailable")
          return
        }
        let volume = Float((args["volume"] as? NSNumber)?.doubleValue ?? 1.0)
        self.speakVoice(
          sourceType: sourceType,
          path: path,
          volume: volume,
          registrar: registrar,
          result: result
        )
      case "stop":
        self.stopVoice()
        result(nil)
      case "setVolume":
        if let args = call.arguments as? [String: Any],
           let rawVolume = (args["volume"] as? NSNumber)?.doubleValue {
          self.voicePlayer?.volume = max(0.0, min(1.0, Float(rawVolume)))
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func speakVoice(
    sourceType: String,
    path: String,
    volume: Float,
    registrar: FlutterPluginRegistrar,
    result: @escaping FlutterResult
  ) {
    stopVoice()

    let fileURL: URL?
    if sourceType == "file" {
      fileURL = URL(fileURLWithPath: path)
    } else {
      let key = registrar.lookupKey(forAsset: path)
      if let bundlePath = Bundle.main.path(forResource: key, ofType: nil) {
        fileURL = URL(fileURLWithPath: bundlePath)
      } else {
        fileURL = nil
      }
    }

    guard let url = fileURL,
          let player = try? AVAudioPlayer(contentsOf: url) else {
      result("unavailable")
      return
    }

    player.delegate = self
    player.volume = max(0.0, min(1.0, volume))
    player.prepareToPlay()
    voicePlayer = player
    pendingVoiceResult = result
    if !player.play() {
      voicePlayer = nil
      pendingVoiceResult = nil
      result("unavailable")
    }
  }

  private func stopVoice() {
    if let player = voicePlayer {
      player.stop()
      voicePlayer = nil
    }
    if let pending = pendingVoiceResult {
      pendingVoiceResult = nil
      pending("interrupted")
    }
  }

  func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    if player === voicePlayer {
      voicePlayer = nil
      let callback = pendingVoiceResult
      pendingVoiceResult = nil
      callback?(flag ? "completed" : "interrupted")
      return
    }
  }

  func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
    if player === voicePlayer {
      voicePlayer = nil
      let callback = pendingVoiceResult
      pendingVoiceResult = nil
      callback?("unavailable")
      return
    }
  }
}
