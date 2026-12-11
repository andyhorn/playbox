import 'dart:async';

import 'package:flutter/services.dart';
import 'package:playbox/ports/voice_port.dart';

/// Offline single-channel [VoicePort] backed by platform audio (`playbox/voice`).
class BundledVoicePort implements VoicePort {
  /// Creates a bundled voice port using [sourceResolver] and platform [channel].
  BundledVoicePort({
    this._sourceResolver = const BundledVoiceSourceResolver(),
    this._channel = defaultChannel,
    double initialVolume = 1.0,
  }) : _volume = initialVolume.clamp(0.0, 1.0).toDouble();

  /// Platform method channel shared with `ios/Runner/AppDelegate.swift`.
  static const MethodChannel defaultChannel = MethodChannel('playbox/voice');

  final VoiceSourceResolver _sourceResolver;
  final MethodChannel _channel;
  double _volume;
  int _generation = 0;
  Completer<VoicePlayResult>? _inFlight;

  @override
  Future<VoicePlayResult> speak(VoiceCue cue) {
    _interruptInFlight();
    final generation = ++_generation;
    final completer = Completer<VoicePlayResult>();
    _inFlight = completer;

    final source = _sourceResolver.resolve(cue);
    final (sourceType, path) = switch (source) {
      BundledVoiceAsset(:final assetPath) => ('asset', assetPath),
      LocalVoiceFile(:final filePath) => ('file', filePath),
    };

    unawaited(_invokeSpeak(generation, completer, sourceType, path));
    return completer.future;
  }

  Future<void> _invokeSpeak(
    int generation,
    Completer<VoicePlayResult> completer,
    String sourceType,
    String path,
  ) async {
    try {
      final rawResult = await _channel.invokeMethod<String>('speak', {
        'sourceType': sourceType,
        'path': path,
        'volume': _volume,
      });
      if (generation != _generation || completer.isCompleted) {
        return;
      }
      _inFlight = null;
      final result = switch (rawResult) {
        'completed' => VoicePlayResult.completed,
        'interrupted' => VoicePlayResult.interrupted,
        _ => VoicePlayResult.unavailable,
      };
      completer.complete(result);
    } on MissingPluginException {
      if (generation != _generation || completer.isCompleted) {
        return;
      }
      _inFlight = null;
      completer.complete(VoicePlayResult.unavailable);
    }
  }

  @override
  Future<void> stop() async {
    _generation++;
    _interruptInFlight();
    try {
      await _channel.invokeMethod<void>('stop');
    } on MissingPluginException {
      // Allow headless/non-iOS hosts without the native voice channel to run cleanly.
    }
  }

  @override
  Future<void> setVolume(double volume) async {
    _volume = volume.clamp(0.0, 1.0).toDouble();
    try {
      await _channel.invokeMethod<void>('setVolume', {
        'volume': _volume,
      });
    } on MissingPluginException {
      // Allow headless/non-iOS hosts without the native voice channel to run cleanly.
    }
  }

  void _interruptInFlight() {
    final pending = _inFlight;
    _inFlight = null;
    if (pending != null && !pending.isCompleted) {
      pending.complete(VoicePlayResult.interrupted);
    }
  }
}
