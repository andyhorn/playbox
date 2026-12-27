import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:playbox/ports/audio_port.dart';

final Random _pitchRandom = Random();

double _randomPlaybackRate() =>
    BundledAudioPort.minRate +
    _pitchRandom.nextDouble() *
        (BundledAudioPort.maxRate - BundledAudioPort.minRate);

/// Offline [AudioPort] that plays bundled `.wav` sound effects via platform audio.
class BundledAudioPort implements AudioPort {
  /// Creates a port; [nextRate] supplies the playback rate for each sound effect.
  const BundledAudioPort({this.nextRate = _randomPlaybackRate});

  /// Slowest playback rate used for subtle pitch variation.
  static const double minRate = 0.96;

  /// Fastest playback rate used for subtle pitch variation.
  static const double maxRate = 1.04;

  /// Supplies the playback rate for non-spoken sound effects.
  final double Function() nextRate;

  static const MethodChannel _channel = MethodChannel('playbox/audio');

  /// Returns the bundled asset path for [cue].
  static String assetForCue(SoundCue cue) => switch (cue) {
    SoundCue.fireStationEntry => 'assets/audio/fire_station_entry.wav',
    SoundCue.digSiteEntry => 'assets/audio/dig_site_entry.wav',
    SoundCue.airplaneSkyEntry => 'assets/audio/airplane_sky_entry.wav',
    SoundCue.oceanReefEntry => 'assets/audio/ocean_reef_entry.wav',
    SoundCue.slimeLabEntry => 'assets/audio/slime_lab_entry.wav',
    SoundCue.trainYardEntry => 'assets/audio/train_yard_entry.wav',
    SoundCue.bugGardenEntry => 'assets/audio/bug_garden_entry.wav',
    SoundCue.shapeSorterEntry => 'assets/audio/shape_sorter_entry.wav',
    SoundCue.moveAndGoEntry => 'assets/audio/move_and_go_entry.wav',
    SoundCue.colorSortEntry => 'assets/audio/color_sort_entry.wav',
    SoundCue.coloringEntry => 'assets/audio/coloring_entry.wav',
    SoundCue.crayonPick => 'assets/audio/crayon_pick.wav',
    SoundCue.crayonStroke => 'assets/audio/crayon_stroke.wav',
    SoundCue.bucketFill => 'assets/audio/bucket_fill.wav',
    SoundCue.coloringPageFlip => 'assets/audio/coloring_page_flip.wav',
    SoundCue.windDownYawn => 'assets/audio/wind_down_yawn.wav',
    SoundCue.windDownChime => 'assets/audio/wind_down_chime.wav',
    SoundCue.fireTruckSiren => 'assets/audio/fire_truck_siren.wav',
    SoundCue.waterSpray => 'assets/audio/water_spray.wav',
    SoundCue.fireOut => 'assets/audio/fire_out.wav',
    SoundCue.fireBigHit => 'assets/audio/fire_big_hit.wav',
    SoundCue.excavatorScoop => 'assets/audio/excavator_scoop.wav',
    SoundCue.dumpTruckLoad => 'assets/audio/dump_truck_load.wav',
    SoundCue.dumpTruckRumble => 'assets/audio/dump_truck_rumble.wav',
    SoundCue.craneStack => 'assets/audio/crane_stack.wav',
    SoundCue.blockKnock => 'assets/audio/block_knock.wav',
    SoundCue.trafficConeBeep => 'assets/audio/traffic_cone_beep.wav',
    SoundCue.cloudPuff => 'assets/audio/cloud_puff.wav',
    SoundCue.skyStarChime => 'assets/audio/sky_star_chime.wav',
    SoundCue.rainbowRingChime => 'assets/audio/rainbow_ring_chime.wav',
    SoundCue.airplaneBarrelRoll => 'assets/audio/airplane_barrel_roll.wav',
    SoundCue.oceanBubblePop => 'assets/audio/ocean_bubble_pop.wav',
    SoundCue.oceanSlimeSquish => 'assets/audio/ocean_slime_squish.wav',
    SoundCue.oceanRevealSplash => 'assets/audio/ocean_reveal_splash.wav',
    SoundCue.oceanPufferBoing => 'assets/audio/ocean_puffer_boing.wav',
    SoundCue.oceanCrabSnap => 'assets/audio/ocean_crab_snap.wav',
    SoundCue.oceanWhaleSong => 'assets/audio/ocean_whale_song.wav',
    SoundCue.oceanSpotRustle => 'assets/audio/ocean_spot_rustle.wav',
    SoundCue.slimeSquish => 'assets/audio/slime_squish.wav',
    SoundCue.slimeBubblePop => 'assets/audio/slime_bubble_pop.wav',
    SoundCue.slimeTreasurePop => 'assets/audio/slime_treasure_pop.wav',
    SoundCue.slimeColorSplash => 'assets/audio/slime_color_splash.wav',
    SoundCue.trainWhistle => 'assets/audio/train_whistle.wav',
    SoundCue.trainBell => 'assets/audio/train_bell.wav',
    SoundCue.trainChug => 'assets/audio/train_chug.wav',
    SoundCue.trainAnimalHop => 'assets/audio/train_animal_hop.wav',
    SoundCue.bugSplatPop => 'assets/audio/bug_splat_pop.wav',
    SoundCue.bugShellBonk => 'assets/audio/bug_shell_bonk.wav',
    SoundCue.bugFlutterChime => 'assets/audio/bug_flutter_chime.wav',
    SoundCue.bugLeafShake => 'assets/audio/bug_leaf_shake.wav',
    SoundCue.bugPowerUpExplosion => 'assets/audio/bug_power_up_explosion.wav',
    SoundCue.shapeSnapChime => 'assets/audio/shape_snap_chime.wav',
    SoundCue.shapeHintPop => 'assets/audio/shape_hint_pop.wav',
    SoundCue.shapeBounceBack => 'assets/audio/shape_bounce_back.wav',
    SoundCue.celebrationFanfare => 'assets/audio/celebration_fanfare.wav',
    SoundCue.moveGoLeft => 'assets/audio/move_go_left.wav',
    SoundCue.moveGoRight => 'assets/audio/move_go_right.wav',
    SoundCue.moveJumpUp => 'assets/audio/move_jump_up.wav',
    SoundCue.moveDuckDown => 'assets/audio/move_duck_down.wav',
    SoundCue.moveStepReward => 'assets/audio/move_step_reward.wav',
    SoundCue.moveGentleWiggle => 'assets/audio/move_gentle_wiggle.wav',
    SoundCue.activityEntryChime => 'assets/audio/activity_entry_chime.wav',
    SoundCue.activityCorrectChime => 'assets/audio/activity_correct_chime.wav',
    SoundCue.activityWrongPlunk => 'assets/audio/activity_wrong_plunk.wav',
    SoundCue.activityCountPop => 'assets/audio/activity_count_pop.wav',
    SoundCue.activityRoundFinaleChime =>
      'assets/audio/activity_round_finale_chime.wav',
    SoundCue.voiceGreetingFireStation =>
      'assets/audio/voice_greeting_fire_station.wav',
    SoundCue.voiceGreetingDigSite => 'assets/audio/voice_greeting_dig_site.wav',
    SoundCue.voiceGreetingAirplaneSky =>
      'assets/audio/voice_greeting_airplane_sky.wav',
    SoundCue.voiceGreetingOceanReef =>
      'assets/audio/voice_greeting_ocean_reef.wav',
    SoundCue.voiceGreetingSlimeLab =>
      'assets/audio/voice_greeting_slime_lab.wav',
    SoundCue.voiceGreetingTrainYard =>
      'assets/audio/voice_greeting_train_yard.wav',
    SoundCue.voiceGreetingBugGarden =>
      'assets/audio/voice_greeting_bug_garden.wav',
    SoundCue.voiceGreetingShapeSorter =>
      'assets/audio/voice_greeting_shape_sorter.wav',
    SoundCue.voiceGreetingMoveAndGo =>
      'assets/audio/voice_greeting_move_and_go.wav',
    SoundCue.voiceGreetingColorSort =>
      'assets/audio/voice_greeting_color_sort.wav',
    SoundCue.voiceShapeCircle => 'assets/audio/voice_shape_circle.wav',
    SoundCue.voiceShapeSquare => 'assets/audio/voice_shape_square.wav',
    SoundCue.voiceShapeTriangle => 'assets/audio/voice_shape_triangle.wav',
    SoundCue.voiceShapeStar => 'assets/audio/voice_shape_star.wav',
    SoundCue.voiceShapeHeart => 'assets/audio/voice_shape_heart.wav',
    SoundCue.voiceShapeDiamond => 'assets/audio/voice_shape_diamond.wav',
    SoundCue.voiceShapeHexagon => 'assets/audio/voice_shape_hexagon.wav',
    SoundCue.voiceShapeMoon => 'assets/audio/voice_shape_moon.wav',
    SoundCue.voiceShapeCloud => 'assets/audio/voice_shape_cloud.wav',
    SoundCue.voiceShapeFlower => 'assets/audio/voice_shape_flower.wav',
    SoundCue.voiceShapePlus => 'assets/audio/voice_shape_plus.wav',
    SoundCue.voiceShapeOval => 'assets/audio/voice_shape_oval.wav',
    SoundCue.voiceColorRed => 'assets/audio/voice_color_red.wav',
    SoundCue.voiceColorBlue => 'assets/audio/voice_color_blue.wav',
    SoundCue.voiceColorYellow => 'assets/audio/voice_color_yellow.wav',
    SoundCue.voiceColorGreen => 'assets/audio/voice_color_green.wav',
    SoundCue.voicePraiseYouDidIt => 'assets/audio/voice_praise_you_did_it.wav',
    SoundCue.voicePraiseNiceJob => 'assets/audio/voice_praise_nice_job.wav',
    SoundCue.voicePraiseWayToGo => 'assets/audio/voice_praise_way_to_go.wav',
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
    final rate = intensity == SoundIntensity.spokenPrompt ? 1.0 : nextRate();
    unawaited(_invokePlay(asset, clampedVolume, rate));
  }

  Future<void> _invokePlay(String asset, double volume, double rate) async {
    try {
      await _channel.invokeMethod<void>('play', {
        'asset': asset,
        'volume': volume,
        'rate': rate,
      });
    } on MissingPluginException {
      // Allow headless/non-iOS hosts without the native audio channel to run cleanly.
    }
  }
}
