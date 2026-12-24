import 'dart:async';

import 'package:flutter/services.dart';
import 'package:playbox/ports/ambient_port.dart';

/// Offline [AmbientPort] that loops bundled `.wav` beds via the native audio engine.
class BundledAmbientPort implements AmbientPort {
  /// Creates a bundled ambient port.
  const BundledAmbientPort();

  static const MethodChannel _channel = MethodChannel('playbox/audio');

  /// Returns the bundled asset path for [bed].
  static String assetForBed(AmbientBed bed) => switch (bed) {
    AmbientBed.fireStation => 'assets/audio/ambient_fire_station.wav',
    AmbientBed.digSite => 'assets/audio/ambient_dig_site.wav',
    AmbientBed.airplaneSky => 'assets/audio/ambient_airplane_sky.wav',
    AmbientBed.oceanReef => 'assets/audio/ambient_ocean_reef.wav',
    AmbientBed.slimeLab => 'assets/audio/ambient_slime_lab.wav',
    AmbientBed.trainYard => 'assets/audio/ambient_train_yard.wav',
    AmbientBed.bugGarden => 'assets/audio/ambient_bug_garden.wav',
    AmbientBed.shapeSorter => 'assets/audio/ambient_shape_sorter.wav',
    AmbientBed.moveAndGo => 'assets/audio/ambient_move_and_go.wav',
    AmbientBed.windDown => 'assets/audio/ambient_wind_down.wav',
  };

  @override
  void playAmbient(AmbientBed bed, {required double volume}) {
    unawaited(
      _invoke('playAmbient', {
        'asset': assetForBed(bed),
        'volume': volume.clamp(0.0, 1.0).toDouble(),
      }),
    );
  }

  @override
  void setAmbientVolume(double volume) {
    unawaited(
      _invoke('setAmbientVolume', {
        'volume': volume.clamp(0.0, 1.0).toDouble(),
      }),
    );
  }

  @override
  void stopAmbient() {
    unawaited(_invoke('stopAmbient', null));
  }

  Future<void> _invoke(String method, Map<String, Object?>? arguments) async {
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } on MissingPluginException {
      // Headless and non-iOS hosts have no native audio channel.
    }
  }
}
