/// Intensity category for sound effects so Quiet Mode can filter loud alerts.
enum SoundIntensity {
  /// Standard sound effect scaled directly by Master Volume.
  standard,

  /// Intense alert sound suppressed when Quiet Mode is enabled.
  loudAlert,

  /// Spoken Activity Prompt softened in Quiet Mode alongside standard SFX.
  spokenPrompt,
}

/// Sound cues routed through [AudioPort].
enum SoundCue {
  /// Entry siren cue for Fire Station.
  fireStationEntry,

  /// Entry cue for Dig Site.
  digSiteEntry,

  /// Entry cue for Airplane Sky.
  airplaneSkyEntry,

  /// Entry cue for Shape Sorter.
  shapeSorterEntry,

  /// Entry cue for Move & Go.
  moveAndGoEntry,

  /// Gentle Wind-Down yawn cue.
  windDownYawn,

  /// Gentle Wind-Down lullaby chime cue.
  windDownChime,

  /// Fire Truck siren cue.
  fireTruckSiren,

  /// Fire Truck horn honk cue, played when the cab is tapped.
  fireTruckHorn,

  /// Fire Truck ladder cue, played as the ladder raises.
  fireTruckLadder,

  /// A small car's friendly horn, as a Road Stop car pulls aside.
  carHorn,

  /// A bright ding as a Road Stop red light turns green.
  lightChangeDing,

  /// The dog bark pitched up, as a Road Stop dog trots off.
  roadDogBark,

  /// Fire Station water spray cue.
  waterSpray,

  /// Fire Station tabby cat meow cue.
  catMeow,

  /// Fire Station hydrant splash cue.
  hydrantSplash,

  /// Fire Station alarm bell, rung at Dispatch.
  stationAlarmBell,

  /// Crackling fire, the need sound of the house fire Rescue Site.
  fireCrackle,

  /// A friendly dog bark, for the station dog and the road dog.
  dogBark,

  /// The bear cub calling for help from the window.
  bearCubVoice,

  /// The bear cub's cheer once it is rescued.
  bearCubCheer,

  /// The bear cub saying goodbye as it waves at the station.
  bearCubGoodbye,

  /// The kitten's cheer once it is rescued.
  kittenCheer,

  /// The soft tap of the station bell, swung by a tap.
  stationBellTap,

  /// The station's bay door rolling up or down.
  bayDoorRoll,

  /// The sparkle-clean chime when the washed Fire Truck reaches clean.
  washSparkleChime,

  /// Dig Site Excavator scoop cue.
  excavatorScoop,

  /// Dig Site Dump Truck load cue.
  dumpTruckLoad,

  /// Dig Site Dump Truck rumble/dump cue.
  dumpTruckRumble,

  /// Dig Site Crane block stack cue.
  craneStack,

  /// Dig Site Crane tower knock cue.
  blockKnock,

  /// Dig Site traffic cone beep cue.
  trafficConeBeep,

  /// Airplane Sky cloud puff whoosh cue.
  cloudPuff,

  /// Airplane Sky floating star collection chime cue.
  skyStarChime,

  /// Airplane Sky rainbow ring glide chime cue.
  rainbowRingChime,

  /// Airplane Sky direct Airplane tap barrel roll cue.
  airplaneBarrelRoll,

  /// Shape Sorter magnetic snap match chime cue.
  shapeSnapChime,

  /// Shape Sorter tap-to-hint gentle pop cue.
  shapeHintPop,

  /// Shape Sorter gentle mismatch bounce-back cue.
  shapeBounceBack,

  /// Shared joyful milestone and board-completion celebration fanfare cue.
  celebrationFanfare,

  /// Move & Go spoken "Go Left!" Prompt cue.
  moveGoLeft,

  /// Move & Go spoken "Go Right!" Prompt cue.
  moveGoRight,

  /// Move & Go spoken "Jump Up!" Prompt cue.
  moveJumpUp,

  /// Move & Go spoken "Duck Down!" Prompt cue.
  moveDuckDown,

  /// Move & Go matching directional action reward cue.
  moveStepReward,

  /// Move & Go non-prompted directional button gentle wiggle cue.
  moveGentleWiggle,

  /// Entry chime for Letters & Numbers Activities.
  activityEntryChime,

  /// Warm ascending chime for a correct Activity Choice Tile tap.
  activityCorrectChime,

  /// Gentle wooden plunk for a non-target Choice Tile tap.
  activityWrongPlunk,

  /// Crisp wooden pop when dropping a prop into a Count Play Drop Zone.
  activityCountPop,

  /// Joyful finale chime after completing a 5-prompt Activity mini-round.
  activityRoundFinaleChime,

  /// Spoken "Fire Station" greeting on entering the destination.
  voiceGreetingFireStation,

  /// Spoken "Dig Site" greeting on entering the destination.
  voiceGreetingDigSite,

  /// Spoken "Airplane Sky" greeting on entering the destination.
  voiceGreetingAirplaneSky,

  /// Spoken "Shape Sorter" greeting on entering the destination.
  voiceGreetingShapeSorter,

  /// Spoken "Move and Go" greeting on entering the destination.
  voiceGreetingMoveAndGo,

  /// Spoken "Circle!" when a Shape Sorter shape snaps into place.
  voiceShapeCircle,

  /// Spoken "Square!" when a Shape Sorter shape snaps into place.
  voiceShapeSquare,

  /// Spoken "Triangle!" when a Shape Sorter shape snaps into place.
  voiceShapeTriangle,

  /// Spoken "Star!" when a Shape Sorter shape snaps into place.
  voiceShapeStar,

  /// Spoken "Heart!" when a Shape Sorter shape snaps into place.
  voiceShapeHeart,

  /// Spoken "Diamond!" when a Shape Sorter shape snaps into place.
  voiceShapeDiamond,

  /// Spoken "Hexagon!" when a Shape Sorter shape snaps into place.
  voiceShapeHexagon,

  /// Spoken "Moon!" when a Shape Sorter shape snaps into place.
  voiceShapeMoon,

  /// Spoken "Cloud!" when a Shape Sorter shape snaps into place.
  voiceShapeCloud,

  /// Spoken "Flower!" when a Shape Sorter shape snaps into place.
  voiceShapeFlower,

  /// Spoken "Plus!" when a Shape Sorter shape snaps into place.
  voiceShapePlus,

  /// Spoken "Oval!" when a Shape Sorter shape snaps into place.
  voiceShapeOval,

  /// Spoken "You did it!" praise when a Shape Sorter board or Move & Go round is completed.
  voicePraiseYouDidIt,

  /// Spoken "Nice job!" praise when a Shape Sorter board or Move & Go round is completed.
  voicePraiseNiceJob,

  /// Spoken "Way to go!" praise when a Shape Sorter board or Move & Go round is completed.
  voicePraiseWayToGo,
}

/// Spoken praise cues that destinations rotate through on each celebration.
const List<SoundCue> praiseCues = [
  SoundCue.voicePraiseYouDidIt,
  SoundCue.voicePraiseNiceJob,
  SoundCue.voicePraiseWayToGo,
];

/// Edge port for playing bundled offline sound effects.
abstract interface class AudioPort {
  /// Plays [cue] tagged with [intensity] scaled by [volume] (`0.0–1.0`).
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1.0,
  });
}

/// Default no-op [AudioPort] used until bundled audio playback is wired.
class SilentAudioPort implements AudioPort {
  /// Creates a no-op [AudioPort].
  const SilentAudioPort();

  @override
  void play(
    SoundCue cue, {
    SoundIntensity intensity = SoundIntensity.standard,
    double volume = 1.0,
  }) {}
}
