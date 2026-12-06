import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/playbox_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/worlds/world_definition.dart';

class _FakeAudioPort implements AudioPort {
  final List<({SoundCue cue, SoundIntensity intensity})> played = [];

  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
  }) {
    played.add((cue: cue, intensity: intensity));
  }
}

void main() {
  test('starts in Home Hub with Fire Station and Dig Site worlds', () {
    final audio = _FakeAudioPort();
    final controller = PlayboxController(audio: audio);

    expect(controller.activeWorld, isNull);
    expect(
      controller.worlds.map((w) => w.id),
      equals([WorldId.fireStation, WorldId.digSite]),
    );
    expect(audio.played, isEmpty);
  });

  test('entering a World plays its signature sound and sets activeWorld', () {
    final audio = _FakeAudioPort();
    final controller = PlayboxController(audio: audio);

    controller.enterWorld(WorldId.fireStation);

    expect(controller.activeWorld?.id, equals(WorldId.fireStation));
    expect(audio.played.length, equals(1));
    expect(audio.played.first.cue, equals(SoundCue.fireStationEntry));
    expect(audio.played.first.intensity, equals(SoundIntensity.loudAlert));
  });

  test('entering Dig Site plays backup beep and returnToHomeHub exits World', () {
    final audio = _FakeAudioPort();
    final controller = PlayboxController(audio: audio);

    controller.enterWorld(WorldId.digSite);
    expect(controller.activeWorld?.id, equals(WorldId.digSite));
    expect(audio.played.last.cue, equals(SoundCue.digSiteEntry));
    expect(audio.played.last.intensity, equals(SoundIntensity.standard));

    controller.returnToHomeHub();
    expect(controller.activeWorld, isNull);
  });
}
