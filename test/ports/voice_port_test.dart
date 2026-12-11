import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/bundled_voice_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/routed_voice_port.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ports/voice_port.dart';

class _FakeClock implements Clock {
  _FakeClock(this._now);

  final DateTime _now;

  @override
  DateTime now() => _now;
}

class _CustomOverrideResolver implements VoiceSourceResolver {
  _CustomOverrideResolver(this.overrides);

  final Map<VoiceCue, String> overrides;

  @override
  VoiceSource resolve(VoiceCue cue) {
    final filePath = overrides[cue];
    if (filePath != null) {
      return LocalVoiceFile(filePath);
    }
    return BundledVoiceAsset(cue.bundledAssetPath);
  }
}

class _FakeVoicePort implements VoicePort {
  final List<VoiceCue> spoken = [];
  final List<double> volumes = [];
  int stopCount = 0;
  Completer<VoicePlayResult>? _inFlight;

  @override
  Future<VoicePlayResult> speak(VoiceCue cue) {
    _inFlight?.complete(VoicePlayResult.interrupted);
    spoken.add(cue);
    final completer = Completer<VoicePlayResult>();
    _inFlight = completer;
    return completer.future;
  }

  void completeCurrent() {
    final current = _inFlight;
    _inFlight = null;
    current?.complete(VoicePlayResult.completed);
  }

  @override
  Future<void> stop() async {
    stopCount++;
    final current = _inFlight;
    _inFlight = null;
    current?.complete(VoicePlayResult.interrupted);
  }

  @override
  Future<void> setVolume(double volume) async {
    volumes.add(volume);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('VoiceCue catalog covers A-Z prompts/reinforcements, 1-10 numbers/counting, and affirmations with unique paths', () {
    final all = VoiceCue.allCues;
    // 26*3 letters + 10*3 numbers/counting + 3 affirmations = 111
    expect(all, hasLength(111));

    final paths = all.map((c) => c.bundledAssetPath).toSet();
    expect(paths, hasLength(all.length));
    for (final path in paths) {
      expect(path, startsWith('assets/audio/voice/'));
      expect(path, endsWith('.m4a'));
    }

    expect(
      const LetterNamePromptCue('a').bundledAssetPath,
      equals('assets/audio/voice/letters/find_name_a.m4a'),
    );
    expect(
      const LetterPhonicsPromptCue('B').bundledAssetPath,
      equals('assets/audio/voice/letters/find_phonics_b.m4a'),
    );
    expect(
      const LetterReinforcementCue('Z').bundledAssetPath,
      equals('assets/audio/voice/letters/reinforce_z.m4a'),
    );
    expect(
      const NumberFindPromptCue(4).bundledAssetPath,
      equals('assets/audio/voice/numbers/find_4.m4a'),
    );
    expect(
      const CountPlayPromptCue(10).bundledAssetPath,
      equals('assets/audio/voice/counting/prompt_10.m4a'),
    );
    expect(
      const CountNumberCue(7).bundledAssetPath,
      equals('assets/audio/voice/counting/count_7.m4a'),
    );
    expect(
      const CountAffirmationCue(CountingAffirmation.yayCountedAll)
          .bundledAssetPath,
      equals('assets/audio/voice/counting/affirm_yay_counted_all.m4a'),
    );
  });

  test('BundledVoicePort interrupts in-flight speech on new speak or stop and supports local file override seam', () async {
    const channel = MethodChannel('playbox/voice');
    final calls = <MethodCall>[];
    final nativeCompleters = <Completer<String>>[];

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'speak') {
        final completer = Completer<String>();
        nativeCompleters.add(completer);
        return completer.future;
      }
      return null;
    });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final resolver = _CustomOverrideResolver({
      const NumberFindPromptCue(4): '/local/parent_voice/find_4.m4a',
    });
    final port = BundledVoicePort(sourceResolver: resolver);

    await port.setVolume(0.75);
    final firstFuture = port.speak(const LetterNamePromptCue('A'));
    await Future<void>.delayed(Duration.zero);

    // Calling speak while first is still playing interrupts the first clip.
    final secondFuture = port.speak(const NumberFindPromptCue(4));
    expect(await firstFuture, equals(VoicePlayResult.interrupted));

    // Verify local file override seam sent sourceType: 'file'.
    final speakCalls = calls.where((c) => c.method == 'speak').toList();
    expect(speakCalls, hasLength(2));
    expect(
      speakCalls[0].arguments,
      equals({
        'sourceType': 'asset',
        'path': 'assets/audio/voice/letters/find_name_a.m4a',
        'volume': 0.75,
      }),
    );
    expect(
      speakCalls[1].arguments,
      equals({
        'sourceType': 'file',
        'path': '/local/parent_voice/find_4.m4a',
        'volume': 0.75,
      }),
    );

    // Complete second clip normally.
    nativeCompleters[1].complete('completed');
    expect(await secondFuture, equals(VoicePlayResult.completed));

    // Calling stop interrupts an in-flight clip.
    final thirdFuture = port.speak(const CountNumberCue(1));
    await Future<void>.delayed(Duration.zero);
    await port.stop();
    expect(await thirdFuture, equals(VoicePlayResult.interrupted));
    expect(calls.any((c) => c.method == 'stop'), isTrue);
  });

  test('RoutedVoicePort applies masterVolume x 0.65 in Quiet Mode and updates volume live', () async {
    final store = InMemorySettingsStore();
    final clock = _FakeClock(DateTime(2026, 12, 10, 18, 0));
    final settings = ParentSettingsController(settings: store, clock: clock);
    final delegate = _FakeVoicePort();
    final routed = RoutedVoicePort(delegate: delegate, settings: settings);
    addTearDown(routed.dispose);

    // Default masterVolume = 1.0, quietMode = false -> 1.0
    expect(routed.effectiveVolume, closeTo(1.0, 0.001));
    expect(delegate.volumes.last, closeTo(1.0, 0.001));

    // Master volume 0.8, Quiet Mode off -> 0.8
    settings.setMasterVolume(0.8);
    expect(routed.effectiveVolume, closeTo(0.8, 0.001));
    expect(delegate.volumes.last, closeTo(0.8, 0.001));

    // Toggle Quiet Mode on -> live-applies 0.8 * 0.65 = 0.52
    settings.setQuietMode(true);
    expect(routed.effectiveVolume, closeTo(0.52, 0.001));
    expect(delegate.volumes.last, closeTo(0.52, 0.001));

    // Toggle Quiet Mode off -> restores 0.8
    settings.setQuietMode(false);
    expect(routed.effectiveVolume, closeTo(0.8, 0.001));
    expect(delegate.volumes.last, closeTo(0.8, 0.001));

    // Delegates speak and stop cleanly.
    final speakFuture = routed.speak(const LetterNamePromptCue('M'));
    delegate.completeCurrent();
    expect(await speakFuture, equals(VoicePlayResult.completed));
    expect(delegate.spoken, equals([const LetterNamePromptCue('M')]));

    await routed.stop();
    expect(delegate.stopCount, equals(1));
  });
}
