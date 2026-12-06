import 'dart:async';

import 'package:flutter/services.dart';
import 'package:playbox/ports/audio_port.dart';

/// Offline [AudioPort] that plays bundled `.wav` sound effects via platform audio.
class BundledAudioPort implements AudioPort {
  const BundledAudioPort();

  static const MethodChannel _channel = MethodChannel('playbox/audio');

  /// Returns the bundled asset path for [cue].
  static String assetForCue(SoundCue cue) => switch (cue) {
        SoundCue.fireStationEntry => 'assets/audio/fire_station_entry.wav',
        SoundCue.digSiteEntry => 'assets/audio/dig_site_entry.wav',
        SoundCue.windDownYawn => 'assets/audio/wind_down_yawn.wav',
        SoundCue.windDownChime => 'assets/audio/wind_down_chime.wav',
        SoundCue.fireTruckSiren => 'assets/audio/fire_truck_siren.wav',
        SoundCue.waterSpray => 'assets/audio/water_spray.wav',
        SoundCue.catMeow => 'assets/audio/cat_meow.wav',
        SoundCue.hydrantSplash => 'assets/audio/hydrant_splash.wav',
        SoundCue.excavatorScoop => 'assets/audio/excavator_scoop.wav',
        SoundCue.dumpTruckLoad => 'assets/audio/dump_truck_load.wav',
        SoundCue.dumpTruckRumble => 'assets/audio/dump_truck_rumble.wav',
        SoundCue.craneStack => 'assets/audio/crane_stack.wav',
        SoundCue.blockKnock => 'assets/audio/block_knock.wav',
        SoundCue.trafficConeBeep => 'assets/audio/traffic_cone_beep.wav',
      };

  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1.0,
  }) {
    if (volume <= 0) return;
    final clampedVolume = volume.clamp(0.0, 1.0).toDouble();
    final asset = assetForCue(cue);
    unawaited(_invokePlay(asset, clampedVolume));
  }

  Future<void> _invokePlay(String asset, double volume) async {
    try {
      await _channel.invokeMethod<void>('play', {
        'asset': asset,
        'volume': volume,
      });
    } on MissingPluginException {
      // Allow headless/non-iOS hosts without the native audio channel to run cleanly.
    }
  }
}
