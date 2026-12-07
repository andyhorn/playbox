import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/bundled_audio_port.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every SoundCue maps to a bundled offline RIFF/WAVE asset', () async {
    for (final cue in SoundCue.values) {
      final assetPath = BundledAudioPort.assetForCue(cue);
      expect(assetPath, startsWith('assets/audio/'));
      expect(assetPath, endsWith('.wav'));

      final data = await rootBundle.load(assetPath);
      final bytes = data.buffer.asUint8List();
      expect(bytes.length, greaterThan(44), reason: '$assetPath must have PCM data');
      expect(String.fromCharCodes(bytes.sublist(0, 4)), equals('RIFF'));
      expect(String.fromCharCodes(bytes.sublist(8, 12)), equals('WAVE'));
    }
  });

  test('BundledAudioPort invokes playbox/audio channel with clamped volume and skips zero volume', () async {
    const channel = MethodChannel('playbox/audio');
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    const port = BundledAudioPort();
    port.play(
      SoundCue.fireTruckSiren,
      intensity: SoundIntensity.loudAlert,
      volume: 0.75,
    );
    await Future<void>.delayed(Duration.zero);

    expect(calls, hasLength(1));
    expect(calls.single.method, equals('play'));
    expect(
      calls.single.arguments,
      equals({
        'asset': 'assets/audio/fire_truck_siren.wav',
        'volume': 0.75,
      }),
    );

    calls.clear();
    port.play(SoundCue.waterSpray, volume: 0.0);
    port.play(SoundCue.waterSpray, volume: -0.2);
    await Future<void>.delayed(Duration.zero);

    expect(calls, isEmpty);
  });

  test('Phase 2 spoken Move & Go Prompt cues map to dedicated bundled .wav paths', () {
    expect(
      BundledAudioPort.assetForCue(SoundCue.moveGoLeft),
      equals('assets/audio/move_go_left.wav'),
    );
    expect(
      BundledAudioPort.assetForCue(SoundCue.moveGoRight),
      equals('assets/audio/move_go_right.wav'),
    );
    expect(
      BundledAudioPort.assetForCue(SoundCue.moveJumpUp),
      equals('assets/audio/move_jump_up.wav'),
    );
    expect(
      BundledAudioPort.assetForCue(SoundCue.moveDuckDown),
      equals('assets/audio/move_duck_down.wav'),
    );
  });

  test('app manifest and iOS Info.plist contain zero network, ad, or external URL entries', () async {
    final pubspec = await File('pubspec.yaml').readAsString();
    expect(pubspec, isNot(contains('http:')));
    expect(pubspec, isNot(contains('dio:')));
    expect(pubspec, isNot(contains('google_mobile_ads')));
    expect(pubspec, isNot(contains('firebase')));
    expect(pubspec, isNot(contains('url_launcher')));

    final infoPlist = await File('ios/Runner/Info.plist').readAsString();
    expect(infoPlist, isNot(contains('NSAppTransportSecurity')));
    expect(infoPlist, isNot(contains('NSUserTrackingUsageDescription')));
    expect(infoPlist, isNot(contains('LSApplicationQueriesSchemes')));
    expect(infoPlist, contains('UIInterfaceOrientationLandscapeLeft'));
    expect(infoPlist, contains('UIInterfaceOrientationLandscapeRight'));
  });
}
