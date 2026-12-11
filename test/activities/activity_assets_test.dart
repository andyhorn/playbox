import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/activities/activity_assets.dart';
import 'package:playbox/ports/voice_port.dart';

const _pngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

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

String _masterWavPathFor(String bundledM4aPath) {
  expect(bundledM4aPath, startsWith('assets/audio/voice/'));
  expect(bundledM4aPath, endsWith('.m4a'));
  return bundledM4aPath
      .replaceFirst('assets/audio/voice/', 'assets_src/audio/voice/')
      .replaceFirst(RegExp(r'\.m4a$'), '.wav');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('VoiceCue bundled .m4a and WAV master inventory', () {
    test('every VoiceCue resolves to a valid bundled ISO BMFF .m4a clip and WAV master', () async {
      expect(VoiceCue.allCues, hasLength(111));

      final seenPaths = <String>{};
      for (final cue in VoiceCue.allCues) {
        final assetPath = cue.bundledAssetPath;
        expect(assetPath, startsWith('assets/audio/voice/'));
        expect(assetPath, endsWith('.m4a'));
        expect(
          seenPaths.add(assetPath),
          isTrue,
          reason: '$cue must map to a unique voice asset path',
        );

        final data = await rootBundle.load(assetPath);
        final bytes = data.buffer.asUint8List();
        expect(
          bytes.length,
          greaterThan(256),
          reason: '$assetPath should contain encoded AAC-LC audio frames',
        );
        expect(
          String.fromCharCodes(bytes.sublist(4, 8)),
          equals('ftyp'),
          reason: '$assetPath must be a valid ISO BMFF (.m4a) container',
        );

        final masterFile = File(_masterWavPathFor(assetPath));
        expect(
          masterFile.existsSync(),
          isTrue,
          reason: 'Lossless WAV master must exist at ${masterFile.path}',
        );
        final wavBytes = await masterFile.readAsBytes();
        expect(
          wavBytes.length,
          greaterThan(44),
          reason: '${masterFile.path} must contain PCM audio data',
        );
        expect(String.fromCharCodes(wavBytes.sublist(0, 4)), equals('RIFF'));
        expect(String.fromCharCodes(wavBytes.sublist(8, 12)), equals('WAVE'));
        final chunks = _inspectRiffWaveChunks(wavBytes);
        expect(chunks.fmtChunkSize, isNotNull);
        expect(chunks.dataChunkSize, isNotNull);
        expect(
          chunks.dataChunkSize!,
          greaterThan(0),
          reason: '${masterFile.path} must have non-empty PCM data chunk',
        );
      }
    });
  });

  group('ActivityAssets Warm Picture-Book sprite catalog', () {
    test('defines all 26 US-phonics anchors reusing C (tabby_cat) and F (fire_truck)', () {
      expect(ActivityAssets.letterAnchors, hasLength(26));
      expect(ActivityAssets.netNewActivityImageAssetPaths, hasLength(30));
      expect(ActivityAssets.allActivityImageAssetPaths, hasLength(34));

      expect(
        ActivityAssets.anchorForLetter('c').assetPath,
        equals('assets/images/tabby_cat.png'),
      );
      expect(
        ActivityAssets.anchorForLetter('F').assetPath,
        equals('assets/images/fire_truck.png'),
      );
      expect(
        ActivityAssets.anchorForLetter('X').anchorWord,
        equals('Fox'),
      );
      expect(
        () => ActivityAssets.anchorForLetter('1'),
        throwsArgumentError,
      );
    });

    test('defines all 6 Count Play props, 3 Drop Zones, and curated thematic pairings', () {
      expect(CountPlayProp.values, hasLength(6));
      expect(CountPlayDropZone.values, hasLength(3));

      final pairedProps = <CountPlayProp>{};
      for (final zone in CountPlayDropZone.values) {
        final props = ActivityAssets.propsForDropZone(zone);
        expect(props, isNotEmpty, reason: '$zone must pair with at least one prop');
        pairedProps.addAll(props);
      }
      expect(
        pairedProps,
        unorderedEquals(CountPlayProp.values),
        reason: 'Every Count Play prop must appear in at least one curated pairing',
      );
    });

    test('every Activity PNG asset resolves with a valid PNG header and non-zero dimensions', () async {
      for (final assetPath in ActivityAssets.allActivityImageAssetPaths) {
        final data = await rootBundle.load(assetPath);
        final bytes = data.buffer.asUint8List();
        expect(bytes.length, greaterThan(64), reason: '$assetPath should be non-empty');
        expect(
          bytes.sublist(0, 8),
          equals(_pngSignature),
          reason: '$assetPath must have a valid PNG signature',
        );

        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        addTearDown(frame.image.dispose);
        expect(frame.image.width, greaterThan(0), reason: '$assetPath width > 0');
        expect(frame.image.height, greaterThan(0), reason: '$assetPath height > 0');
      }
    });
  });

  group('pubspec.yaml asset declarations', () {
    test('declares Activity voice and image subdirectories and excludes assets_src/', () async {
      final pubspec = await File('pubspec.yaml').readAsString();
      final activeLines = pubspec
          .split('\n')
          .map((line) => line.split('#').first.trim())
          .where((line) => line.isNotEmpty)
          .toList();

      expect(activeLines, contains('- assets/audio/voice/letters/'));
      expect(activeLines, contains('- assets/audio/voice/numbers/'));
      expect(activeLines, contains('- assets/audio/voice/counting/'));
      expect(activeLines, contains('- assets/images/activities/anchors/'));
      expect(activeLines, contains('- assets/images/activities/count_play/'));
      expect(
        activeLines.any((line) => line.contains('assets_src/')),
        isFalse,
        reason: 'Lossless WAV masters in assets_src/ must never be bundled',
      );
    });
  });
}
