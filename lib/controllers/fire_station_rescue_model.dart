/// @docImport 'package:playbox/controllers/fire_station_controller.dart';
library;

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/fire_station_road_stops.dart';
import 'package:playbox/controllers/hotspot.dart';

/// Visual effect types emitted by [FireStationController] for the Flame canvas.
enum FireStationEffectType {
  /// Fires once when a touch starts spraying, so even a tap that lifts before
  /// the next frame shows its stream.
  waterStream,

  /// The stream splashes where it lands.
  waterSplash,

  /// The Fire Truck honks: it squashes, puffs and flashes its headlights.
  fireTruckHonk,

  /// A Zzz floats up where the child touches at Night.
  sleepyZzz,

  /// A tapped cloud puffs.
  cloudPuff,

  /// The hydrant splashes a little fountain.
  hydrantFountain,

  /// The washed Fire Truck sparkles clean.
  washSparkle,

  /// The need bubble appears, at Dispatch over the bay door and again over
  /// the Rescue Site.
  needBubbleShow,

  /// The need bubble pops because the Rescue Site's job is done.
  needBubblePop,

  /// The need bubble pulses with each ring of a Quiet Mode alarm.
  needBubblePulse,

  /// A gentle pulse over the need bubble when the child has stopped helping.
  helpNudge,

  /// A house fire flame goes out in a puff of steam.
  flameOut,

  /// The truck has parked back at the station after a Rescue.
  parkingCelebration,

  /// The rescuee bursts into hearts as it cheers.
  rescueeHearts,

  /// A gentle pulse on a Road Stop the truck has waited at for a while.
  roadStopNudge,

  /// A tapped Road Stop car honks and pulls aside.
  carPullAside,

  /// A tapped Road Stop red light turns green.
  redLightGreen,

  /// A tapped Road Stop dog barks and trots off.
  dogTrotOff,
}

/// One of the flames burning on the house at the house fire Rescue Site.
class HouseFlame {
  /// Creates a flame burning at [position] that goes out once the stream has
  /// covered it for [sprayToPutOut] in total.
  HouseFlame(this.position, {required this.sprayToPutOut});

  /// Width and height of the area the stream must cover to spray a flame.
  static const Size hitSize = Size(150, 150);

  /// Centre of the flame in World space.
  final Offset position;

  /// How long the stream must cover the flame, in total, to put it out.
  final Duration sprayToPutOut;

  Duration _sprayed = Duration.zero;

  /// The area the stream must cover to spray this flame.
  Rect get hitRect => Rect.fromCenter(
    center: position,
    width: hitSize.width,
    height: hitSize.height,
  );

  /// How big the flame still burns, from 1 (full) down to 0 (out).
  double get strength =>
      math.max(0, 1 - _sprayed.inMicroseconds / sprayToPutOut.inMicroseconds);

  /// Whether the flame has gone out.
  bool get isOut => strength == 0;

  /// Counts [elapsed] more of the stream covering this flame.
  void spray(Duration elapsed) => _sprayed += elapsed;
}

/// How far along a Road Stop is.
enum RoadStopState {
  /// It blocks the road and waits for a tap.
  blocking,

  /// The truck has waited at it long enough that it pulses with a sound.
  nudging,

  /// A tap has cleared it out of the way.
  cleared,
}

/// A Hotspot on the road during a Rescue that blocks the Fire Truck until the
/// child taps it. It never clears by itself.
class RoadStop {
  /// Creates a [kind] stop standing [lead] ahead of where the Fire Truck's
  /// centre waits, at [truckWaitX]. It first nudges once the truck has
  /// waited [firstNudgeAfter], then every [nudgeInterval]. [onReact] runs
  /// when a tap clears it.
  RoadStop({
    required this.kind,
    required this.truckWaitX,
    required double lead,
    required Duration firstNudgeAfter,
    required this._nudgeInterval,
    required void Function(Hotspot<RoadStopKind> hotspot) onReact,
  }) : _nextNudgeAt = firstNudgeAfter,
       hotspot = Hotspot(
         kind: kind,
         position: roadStopArt(kind, truckWaitX + lead).center,
         size: roadStopHitSize(kind),
         reactionDuration: const Duration(milliseconds: 700),
         onReact: onReact,
       );

  /// What this Road Stop is.
  final RoadStopKind kind;

  /// Where the Fire Truck's centre waits while this stop blocks the road.
  final double truckWaitX;

  /// The shared Hotspot that takes this stop's tap.
  final Hotspot<RoadStopKind> hotspot;

  final Duration _nudgeInterval;
  RoadStopState _state = RoadStopState.blocking;
  Duration _truckWaited = Duration.zero;
  Duration _nextNudgeAt;

  /// How far along this stop is.
  RoadStopState get state => _state;

  /// Whether a tap has cleared this stop.
  bool get isCleared => _state == RoadStopState.cleared;

  /// Centre of the stop in World space.
  Offset get position => hotspot.position;

  /// The stop's touch area in World space.
  Rect get hitRect => hotspot.hitRect;

  /// Where the stop is drawn in World space.
  Rect get artRect => roadStopArt(kind, position.dx);

  /// Marks this stop cleared by a tap.
  void clear() => _state = RoadStopState.cleared;

  /// Counts [elapsed] more of the truck waiting at this stop, and returns
  /// whether the stop should nudge now.
  bool holdTruckFor(Duration elapsed) {
    _truckWaited += elapsed;
    if (_truckWaited < _nextNudgeAt) return false;
    _nextNudgeAt = _truckWaited + _nudgeInterval;
    _state = RoadStopState.nudging;
    return true;
  }
}

/// The stages of a Rescue, owned by [FireStationController].
enum RescuePhase {
  /// The truck is parked at the station between Rescues.
  stationTime,

  /// The station alarm is ringing and waits for a truck tap.
  dispatch,

  /// The truck drives itself down the road to the Rescue Site.
  journey,

  /// The truck has arrived and the child does the helping.
  rescueSite,

  /// The rescuee cheers, the truck drives home, parks and celebrates, and
  /// the rescuee says goodbye.
  returnHome,

  /// Wind-Down: the World sleeps where it stopped and nothing advances.
  night,
}

/// The places a Rescue can travel to.
enum RescueSiteKind {
  /// A burning house with three flames to spray out.
  houseFire,

  /// A tree with a kitten on a branch, reached by raising the ladder.
  catTree,
}

/// The picture bubble that shows what needs help.
@immutable
class NeedBubble {
  /// Creates a need bubble for [site] centred on [position] in World space.
  const NeedBubble({required this.site, required this.position});

  /// Which Rescue Site the bubble's picture shows.
  final RescueSiteKind site;

  /// Centre of the bubble in World space.
  final Offset position;
}

/// Transient visual effect event emitted by [FireStationController].
class FireStationEffectEvent {
  /// Creates a Fire Station visual effect event at [position].
  const FireStationEffectEvent({
    required this.type,
    required this.position,
    this.targetPosition,
    this.subdued = false,
  });

  /// Kind of visual effect to spawn.
  final FireStationEffectType type;

  /// Origin coordinate in World space.
  final Offset position;

  /// Optional destination coordinate for directional water streams.
  final Offset? targetPosition;

  /// Whether Quiet Mode asks the canvas to soften celebratory sparkles.
  final bool subdued;
}

/// Who rides in the Fire Truck's cab; sent to Rive as the value's name.
enum TruckRider {
  /// The cab is empty.
  none,

  /// The rescued kitten rides home.
  kitten,

  /// The rescued bear cub rides home.
  bearCub,
}

/// The rescuees a Rescue saves.
enum RescueeKind {
  /// The bear cub in overalls, waiting in the burning house's window.
  bearCub,

  /// The upright kitten in a little shirt, calling from the cat tree's
  /// branch.
  kitten,
}

/// What a rescuee is doing; sent to Rive as the value's name.
enum RescueePose {
  /// Calling for help at the Rescue Site.
  waiting,

  /// Jumping and cheering once it is rescued.
  cheer,

  /// Waving goodbye beside the parked truck.
  wave,

  /// Walking home after the goodbye.
  walk,

  /// Asleep at Night.
  sleeping,
}

/// The rescuee the canvas draws, standing in the World.
@immutable
class Rescuee {
  /// Creates a [kind] rescuee in [pose], centred on [position] in World space.
  const Rescuee({
    required this.kind,
    required this.pose,
    required this.position,
  });

  /// Which rescuee this is.
  final RescueeKind kind;

  /// What the rescuee is doing.
  final RescueePose pose;

  /// Centre of the rescuee in World space.
  final Offset position;
}
