import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/ports/ambient_port.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/bundled_ambient_port.dart';
import 'package:playbox/ports/bundled_audio_port.dart';

({int? fmtChunkSize, int? dataChunkSize}) _inspectRiffWaveChunks(
  Uint8List bytes,
) {
  final byteData = ByteData.sublistView(bytes);
  int? fmtChunkSize;
  int? dataChunkSize;

  var offset = 12;
  while (offset + 8 <= bytes.length) {
    final chunkId = String.fromCharCodes(bytes.sublist(offset, offset + 4));
    final chunkSize = byteData.getUint32(offset + 4, Endian.little);
    final payloadEnd = offset + 8 + chunkSize;
    expect(
      payloadEnd,
      lessThanOrEqualTo(bytes.length),
      reason: 'RIFF chunk "$chunkId" size ($chunkSize) must fit within file',
    );
    if (chunkId == 'fmt ') {
      fmtChunkSize = chunkSize;
    } else if (chunkId == 'data') {
      dataChunkSize = chunkSize;
    }
    offset = payloadEnd + (chunkSize.isOdd ? 1 : 0);
  }

  return (fmtChunkSize: fmtChunkSize, dataChunkSize: dataChunkSize);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every SoundCue maps to a bundled offline RIFF/WAVE asset with non-empty PCM data chunk', () async {
    expect(SoundCue.values, hasLength(94));

    final seenPaths = <String>{};
    for (final cue in SoundCue.values) {
      final assetPath = BundledAudioPort.assetForCue(cue);
      expect(assetPath, startsWith('assets/audio/'));
      expect(assetPath, endsWith('.wav'));
      expect(
        seenPaths.add(assetPath),
        isTrue,
        reason: '$cue should map to a dedicated audio asset path',
      );

      final data = await rootBundle.load(assetPath);
      final bytes = data.buffer.asUint8List();
      expect(
        bytes.length,
        greaterThan(44),
        reason: '$assetPath must have PCM data',
      );
      expect(String.fromCharCodes(bytes.sublist(0, 4)), equals('RIFF'));
      expect(String.fromCharCodes(bytes.sublist(8, 12)), equals('WAVE'));

      final chunks = _inspectRiffWaveChunks(bytes);
      expect(
        chunks.fmtChunkSize,
        isNotNull,
        reason: '$assetPath must contain a WAV fmt chunk',
      );
      expect(
        chunks.fmtChunkSize!,
        greaterThanOrEqualTo(16),
        reason: '$assetPath fmt chunk must be at least 16 bytes',
      );
      expect(
        chunks.dataChunkSize,
        isNotNull,
        reason: '$assetPath must contain a WAV data chunk',
      );
      expect(
        chunks.dataChunkSize!,
        greaterThan(0),
        reason:
            '$assetPath data chunk must contain non-zero audio sample bytes',
      );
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

    final port = BundledAudioPort(nextRate: () => 1.03);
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
        'rate': 1.03,
      }),
    );

    calls.clear();
    port.play(SoundCue.waterSpray, volume: 0.0);
    port.play(SoundCue.waterSpray, volume: -0.2);
    await Future<void>.delayed(Duration.zero);

    expect(calls, isEmpty);
  });

  test(
    'spoken prompts keep their natural pitch while sound effects vary',
    () async {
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

      final port = BundledAudioPort(nextRate: () => 1.04);
      port.play(SoundCue.moveGoLeft, intensity: SoundIntensity.spokenPrompt);
      port.play(
        SoundCue.voiceShapeStar,
        intensity: SoundIntensity.spokenPrompt,
      );
      port.play(SoundCue.shapeSnapChime);
      await Future<void>.delayed(Duration.zero);

      expect(
        calls.map((c) => (c.arguments as Map)['rate']),
        equals([1.0, 1.0, 1.04]),
      );
    },
  );

  test(
    'default pitch variation stays within 0.96-1.04 and actually varies',
    () async {
      const channel = MethodChannel('playbox/audio');
      final rates = <double>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            rates.add((call.arguments as Map)['rate'] as double);
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      const port = BundledAudioPort();
      for (var i = 0; i < 200; i++) {
        port.play(SoundCue.blockKnock);
      }
      await Future<void>.delayed(Duration.zero);

      expect(rates, hasLength(200));
      expect(rates.every((r) => r >= 0.96 && r <= 1.04), isTrue);
      expect(rates.toSet().length, greaterThan(20));
    },
  );

  test(
    'every AmbientBed maps to a bundled looping WAV with PCM data',
    () async {
      expect(AmbientBed.values, hasLength(10));
      final seen = <String>{};
      for (final bed in AmbientBed.values) {
        final path = BundledAmbientPort.assetForBed(bed);
        expect(path, startsWith('assets/audio/ambient_'));
        expect(seen.add(path), isTrue);
        final bytes = (await rootBundle.load(path)).buffer.asUint8List();
        expect(String.fromCharCodes(bytes.sublist(0, 4)), equals('RIFF'));
        final chunks = _inspectRiffWaveChunks(bytes);
        expect(
          chunks.dataChunkSize,
          greaterThan(22050 * 2 * 8),
          reason: '$path should loop at least 8 seconds',
        );
      }
    },
  );

  test(
    'BundledAmbientPort sends play, volume and stop over the audio channel',
    () async {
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

      const port = BundledAmbientPort();
      port.playAmbient(AmbientBed.digSite, volume: 1.4);
      port.setAmbientVolume(-1);
      port.stopAmbient();
      await Future<void>.delayed(Duration.zero);

      expect(
        calls.map((c) => c.method),
        equals(['playAmbient', 'setAmbientVolume', 'stopAmbient']),
      );
      expect(
        calls[0].arguments,
        equals({'asset': 'assets/audio/ambient_dig_site.wav', 'volume': 1.0}),
      );
      expect(calls[1].arguments, equals({'volume': 0.0}));
    },
  );

  test(
    'every bundled top-level audio file is reachable from a cue or ambient bed',
    () {
      final mapped = {
        for (final cue in SoundCue.values) BundledAudioPort.assetForCue(cue),
        for (final bed in AmbientBed.values)
          BundledAmbientPort.assetForBed(bed),
      };
      final onDisk = Directory('assets/audio')
          .listSync()
          .whereType<File>()
          .map((f) => 'assets/audio/${f.uri.pathSegments.last}')
          .where((p) => p.endsWith('.wav'))
          .toSet();

      expect(
        onDisk.difference(mapped),
        isEmpty,
        reason: 'orphaned audio files',
      );
      expect(mapped.difference(onDisk), isEmpty, reason: 'missing audio files');
    },
  );

  test(
    'spoken greetings, shape names and praise are dedicated voice clips',
    () async {
      final spoken = SoundCue.values.where(
        (cue) => cue.name.startsWith('voice'),
      );
      expect(spoken, hasLength(29));
      for (final cue in spoken) {
        final path = BundledAudioPort.assetForCue(cue);
        expect(path, startsWith('assets/audio/voice_'));
        final bytes = (await rootBundle.load(path)).buffer.asUint8List();
        expect(
          _inspectRiffWaveChunks(bytes).dataChunkSize,
          greaterThan(0),
          reason: path,
        );
      }
    },
  );

  test(
    'Phase 2 spoken Move & Go Prompt cues map to dedicated bundled .wav paths',
    () {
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
    },
  );

  test('app manifest and iOS Info.plist contain zero network, ad, or external URL entries', () async {
    final pubspec = await File('pubspec.yaml').readAsString();
    final pubspecActiveLines = pubspec
        .split('\n')
        .map((line) => line.split('#').first.trim())
        .where((line) => line.isNotEmpty)
        .join('\n');
    expect(pubspecActiveLines, isNot(contains('http:')));
    expect(pubspecActiveLines, isNot(contains('dio:')));
    expect(pubspecActiveLines, isNot(contains('google_mobile_ads')));
    expect(pubspecActiveLines, isNot(contains('firebase')));
    expect(pubspecActiveLines, isNot(contains('url_launcher')));
    expect(pubspecActiveLines, isNot(contains('webview_flutter')));
    expect(pubspecActiveLines, isNot(contains('in_app_purchase')));
    expect(pubspecActiveLines, isNot(contains('http://')));
    expect(pubspecActiveLines, isNot(contains('https://')));

    final infoPlist = await File('ios/Runner/Info.plist').readAsString();
    final infoPlistWithoutDoctype = infoPlist
        .split('\n')
        .where((line) => !line.trimLeft().startsWith('<!DOCTYPE'))
        .join('\n');
    expect(infoPlist, isNot(contains('NSAppTransportSecurity')));
    expect(infoPlist, isNot(contains('NSUserTrackingUsageDescription')));
    expect(infoPlist, isNot(contains('LSApplicationQueriesSchemes')));
    expect(infoPlist, isNot(contains('CFBundleURLTypes')));
    expect(infoPlist, isNot(contains('GADApplicationIdentifier')));
    expect(infoPlistWithoutDoctype, isNot(contains('http://')));
    expect(infoPlistWithoutDoctype, isNot(contains('https://')));
    expect(infoPlist, contains('UIInterfaceOrientationLandscapeLeft'));
    expect(infoPlist, contains('UIInterfaceOrientationLandscapeRight'));
  });
}
