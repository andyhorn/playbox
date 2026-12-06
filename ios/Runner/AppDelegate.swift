import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, AVAudioPlayerDelegate {
  private var activePlayers: Set<AVAudioPlayer> = []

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
    let channel = FlutterMethodChannel(
      name: "playbox/audio",
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "play",
            let args = call.arguments as? [String: Any],
            let asset = args["asset"] as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      let volume = Float((args["volume"] as? NSNumber)?.doubleValue ?? 1.0)
      self?.playAsset(asset, volume: volume, registrar: registrar)
      result(nil)
    }
  }

  private func playAsset(
    _ asset: String,
    volume: Float,
    registrar: FlutterPluginRegistrar
  ) {
    let key = registrar.lookupKey(forAsset: asset)
    guard let path = Bundle.main.path(forResource: key, ofType: nil) else {
      return
    }
    let url = URL(fileURLWithPath: path)
    guard let player = try? AVAudioPlayer(contentsOf: url) else {
      return
    }
    player.delegate = self
    player.volume = max(0.0, min(1.0, volume))
    player.prepareToPlay()
    activePlayers.insert(player)
    player.play()
  }

  func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    activePlayers.remove(player)
  }
}
