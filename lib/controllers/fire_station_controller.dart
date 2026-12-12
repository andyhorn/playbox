import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:playbox/controllers/fire_station_hotspots.dart';
import 'package:playbox/controllers/fire_station_road_stops.dart';
import 'package:playbox/controllers/hotspot.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';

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
  HouseFlame._(this.position);

  /// Width and height of the area the stream must cover to spray a flame.
  static const Size hitSize = Size(150, 150);

  /// Centre of the flame in World space.
  final Offset position;

  Duration _sprayed = Duration.zero;

  /// The area the stream must cover to spray this flame.
  Rect get hitRect => Rect.fromCenter(
    center: position,
    width: hitSize.width,
    height: hitSize.height,
  );

  /// How big the flame still burns, from 1 (full) down to 0 (out).
  double get strength => math.max(
    0,
    1 -
        _sprayed.inMicroseconds /
            FireStationController.flameSprayDuration.inMicroseconds,
  );

  /// Whether the flame has gone out.
  bool get isOut => strength == 0;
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
  RoadStop._({
    required this.kind,
    required this.truckWaitX,
    required void Function(Hotspot<RoadStopKind> hotspot) onReact,
  }) : hotspot = Hotspot(
         kind: kind,
         position: roadStopArt(
           kind,
           truckWaitX + FireStationController.roadStopLead,
         ).center,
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

  RoadStopState _state = RoadStopState.blocking;
  Duration _truckWaited = Duration.zero;
  Duration _nextNudgeAt = FireStationController.helpNudgeDelay;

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

  /// Wind-Down: the scene sleeps where it stopped and nothing advances.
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

/// Pure-Dart controller for the Fire Station World.
class FireStationController extends ChangeNotifier {
  /// Creates a Fire Station controller backed by [audio], [clock], and [parentSettings].
  ///
  /// [random] picks the first Rescue Site of the visit, the Road Stops and
  /// the wait between Rescues.
  FireStationController({
    required this._audio,
    required this._clock,
    required ParentSettingsController parentSettings,
    math.Random? random,
  }) : _parentSettings = parentSettings,
       _random = random ?? math.Random(),
       _isNight = parentSettings.windDownActive,
       _sawWindDown = parentSettings.windDownActive,
       _sawWindDownNow = parentSettings.windDownTriggeredImmediately,
       _lastTickAt = _clock.now() {
    _nextSite = _random.nextBool()
        ? RescueSiteKind.catTree
        : RescueSiteKind.houseFire;
    _hotspots = buildStationHotspots(onReact: _reactToHotspot);
    _parentSettings.addListener(_handleParentSettingsChanged);
  }

  /// Virtual size of the camera's view onto the World.
  static const Size defaultViewportSize = Size(1366, 1024);

  /// The whole horizontal World, several viewports wide.
  static const Size worldSize = Size(5464, 1024);

  /// The fire station building at the left end of the World.
  static const Rect stationRect = Rect.fromLTRB(140, 420, 900, 800);

  /// The station's open bay, where the Fire Truck parks.
  static const Rect bayRect = Rect.fromLTRB(260, 540, 780, 800);

  /// The road, running from the station out to the far end of the World.
  static const Rect roadBand = Rect.fromLTRB(0, 800, 5464, 1024);

  /// The asphalt the Fire Truck and the Road Stops drive and stand on, below
  /// the strip of pavement along the top of [roadBand].
  static const Rect roadAsphalt = Rect.fromLTRB(0, 836, 5464, 1024);

  /// Center of the Fire Truck Toy, parked in the station's open bay.
  static const Offset defaultTruckPosition = Offset(500, 763);

  /// The World point the camera centres on while it holds on the station.
  static const Offset stationCameraTarget = Offset(683, 512);

  /// Display dimensions for the Fire Truck Toy, about 1.6 times its first
  /// size with the same proportions.
  static const Size defaultTruckSize = Size(416, 246);

  /// Minimum interval between continuous water-spray audio cues while dragging.
  static const Duration dragSprayAudioInterval = Duration(milliseconds: 250);

  /// Distance a touch must travel from where it landed before a Hotspot
  /// touch becomes a water stream.
  static const double dragThreshold = 12.0;

  static const double _truckHitPadding = 20.0;

  static const double _truckArtAspect = 260 / 154;

  // The mouth of `NozzleTip` in the 260×154 `FireTruck` artboard.
  static const Offset _nozzleArtFraction = Offset(0.895, 0.071);

  // The `Ladder` node's pivot and rail length in the `FireTruck` artboard,
  // and its rotation in the `ladder6` pose at full lift.
  static const Offset _ladderPivotArt = Offset(30, 28);
  static const double _ladderLengthArt = 130;
  static const double _ladderFullLiftRadians = 0.4537856055185257;

  // Covers the ladder from down to fully raised, with room for a finger, and
  // stops at the top of the truck's body.
  static const Rect _ladderTouchArt = Rect.fromLTRB(14, -44, 168, 44);

  /// How long the first Station Time of a visit lasts before the alarm.
  static const Duration firstVisitAlarmDelay = Duration(seconds: 10);

  /// Shortest Station Time between Rescues.
  static const Duration betweenRescuesMinWait = Duration(seconds: 20);

  /// Longest Station Time between Rescues.
  static const Duration betweenRescuesMaxWait = Duration(seconds: 40);

  /// How long Station Time must have run before a bell tap calls the alarm
  /// early.
  static const Duration bellLockout = Duration(seconds: 8);

  /// The volume Hotspot sounds play at while the alarm rings, so they duck
  /// under it.
  static const double alarmDuckVolume = 0.5;

  /// How often the alarm bell rings again while it waits for a truck tap.
  static const Duration alarmRepeatInterval = Duration(seconds: 4);

  /// Where the need bubble shows over the bay door at Dispatch.
  static const Offset bayNeedBubblePosition = Offset(520, 330);

  /// How long the truck drives on plain road from the bay to the Rescue
  /// Site.
  static const Duration journeyDriveDuration = Duration(seconds: 7);

  /// How far ahead of the waiting Fire Truck's centre a Road Stop stands,
  /// far enough that a truck tap never lands on the stop.
  static const double roadStopLead = 420;

  /// Where the Fire Truck's centre waits before each Road Stop. The stops
  /// split the plain drive into equal legs.
  static final List<double> roadStopTruckWaitXs = [
    for (var leg = 1; leg <= 2; leg++)
      defaultTruckPosition.dx +
          (siteTruckPosition.dx - defaultTruckPosition.dx) * leg / 3,
  ];

  /// How often the siren sounds again during the Journey.
  static const Duration sirenRepeatInterval = Duration(seconds: 2);

  /// Where the Fire Truck stops at the Rescue Site.
  static const Offset siteTruckPosition = Offset(3900, 763);

  /// The burning house at the house fire Rescue Site.
  static const Rect houseRect = Rect.fromLTRB(4200, 470, 4760, 800);

  /// Where the flames burn on the house.
  static const List<Offset> houseFlamePositions = [
    Offset(4300, 610),
    Offset(4480, 450),
    Offset(4660, 610),
  ];

  /// Where the need bubble shows over the house.
  static const Offset houseNeedBubblePosition = Offset(4480, 290);

  /// The branch the kitten waits on at the cat tree. The ladder's tip reaches
  /// it at full lift.
  static const Rect catTreeBranchRect = Rect.fromLTRB(3900, 577, 4200, 607);

  /// The trunk of the cat tree, standing on the road's verge behind the
  /// truck.
  static const Rect catTreeTrunkRect = Rect.fromLTRB(4170, 383, 4240, 800);

  /// Where the kitten stands on the branch, at the ladder's tip.
  static const Offset catTreeBranchRescueePosition = Offset(3950, 493);

  /// Where the need bubble shows over the kitten on the branch.
  static const Offset catTreeNeedBubblePosition = Offset(3950, 298);

  /// Where the kitten stands once it has slid down the ladder, at the
  /// ladder's foot on the truck's roof.
  static const Offset catTreeLadderFootRescueePosition = Offset(3745, 596);

  /// How many taps on the ladder raise it from down to the branch.
  static const int ladderSteps = 3;

  /// How far up, in World pixels, a drag on the ladder travels to raise it
  /// from down to the branch.
  static const double ladderDragTravel = 200;

  /// How long the kitten takes to climb onto the ladder and slide down it.
  static const Duration kittenClimbDownDuration = Duration(seconds: 2);

  /// How long the stream must cover a flame, in total, to put it out.
  static const Duration flameSprayDuration = Duration(milliseconds: 1500);

  /// How long the child may go without helping at a Rescue Site before the
  /// help nudge starts.
  static const Duration helpNudgeDelay = Duration(seconds: 5);

  /// How often the help nudge repeats once it has started.
  static const Duration helpNudgeInterval = Duration(seconds: 4);

  /// Display size of a standing rescuee in World space.
  static const Size rescueeSize = Size(150, 190);

  /// Where the rescuee stands in the burning house's window.
  static const Offset houseWindowRescueePosition = Offset(4480, 705);

  /// How long the rescuee cheers at the Rescue Site before it climbs into
  /// the cab and the truck drives home.
  static const Duration rescueeCheerDuration = Duration(seconds: 2);

  /// Where the rescuee stands to wave goodbye, just off the parked truck's
  /// front bumper.
  static const Offset rescueeGoodbyePosition = Offset(830, 705);

  /// Where the rescuee's walk home ends, just past the right edge of the
  /// station view.
  static const Offset rescueeWalkEndPosition = Offset(1460, 705);

  /// How long the rescuee waves goodbye beside the parked truck.
  static const Duration rescueeWaveDuration = Duration(seconds: 2);

  /// How long the rescuee takes to walk home off the screen.
  static const Duration rescueeWalkDuration = Duration(seconds: 3);

  /// How long the stream must cover the dusty truck to wash away one
  /// [washDirtStep] of dust.
  static const Duration washStepDuration = Duration(milliseconds: 750);

  /// How much dust one [washStepDuration] of spray washes away. It matches
  /// the truck art's dust steps, so the truck looks clean when the sparkle
  /// plays.
  static const double washDirtStep = 0.25;

  /// How long the truck takes to drive home from the Rescue Site.
  static const Duration returnDriveDuration = Duration(seconds: 7);

  /// How long the parking celebration plays; it cannot be skipped.
  static const Duration parkingCelebrationDuration = Duration(seconds: 2);

  /// How far right of the truck the camera centres, which keeps the truck
  /// about a third of the way in from the left with the road ahead in view.
  static const double cameraLeadX = 183;

  final AudioPort _audio;
  final Clock _clock;
  final ParentSettingsController _parentSettings;
  final math.Random _random;

  DateTime _lastTickAt;
  _RescueStage _phase = _RescueStage.stationTime;
  Duration _phaseElapsed = Duration.zero;
  Duration _stationWait = firstVisitAlarmDelay;
  Duration _nextRepeatCueAt = Duration.zero;
  RescueSiteKind? _activeSite;
  late RescueSiteKind _nextSite;
  NeedBubble? _needBubble;
  double _truckX = defaultTruckPosition.dx;
  bool _truckFacingRight = true;
  _ReturnStep _returnStep = _ReturnStep.cheer;
  double _truckDirt = 0;
  double _ladderLift = 0;
  Duration _washSprayed = Duration.zero;
  bool _isBayDoorOpen = true;
  List<HouseFlame> _houseFlames = const [];
  List<RoadStop> _roadStops = const [];
  Duration _sinceHelp = Duration.zero;
  Duration _nextNudgeAt = helpNudgeDelay;

  final StreamController<FireStationEffectEvent> _effectsController =
      StreamController<FireStationEffectEvent>.broadcast(sync: true);

  DateTime? _lastSprayAudioAt;
  bool _isNight;
  bool _nightWaitsForRescue = false;
  bool _sawWindDown;
  bool _sawWindDownNow;
  bool _nextSleepCueIsChime = false;
  final Map<int, _TrackedPointer> _pointers = {};
  int? _streamPointer;
  Offset? _streamTarget;
  late final List<Hotspot<StationHotspotKind>> _hotspots;

  /// Virtual size of the camera's view onto the World.
  Size get viewportSize => defaultViewportSize;

  /// The World point the camera centres on.
  ///
  /// It stays on the station while the truck is parked, follows the truck
  /// while it drives, and holds still on the Rescue Site while the truck is
  /// stopped there.
  Offset get cameraTarget {
    final halfWidth = viewportSize.width / 2;
    final followX = (_truckX + cameraLeadX).clamp(
      halfWidth,
      worldSize.width - halfWidth,
    );
    return Offset(followX, stationCameraTarget.dy);
  }

  /// The part of the World the camera shows.
  Rect get cameraView => Rect.fromCenter(
    center: cameraTarget,
    width: viewportSize.width,
    height: viewportSize.height,
  );

  /// Centre of the Fire Truck Toy in World space.
  Offset get truckPosition => Offset(_truckX, defaultTruckPosition.dy);

  /// Display size for the anchored Fire Truck Toy.
  Size get truckSize => defaultTruckSize;

  /// Water nozzle on the Fire Truck roof, placed on the truck art as it is
  /// fitted into [truckSize] and mirrored when the truck faces left.
  Offset get nozzlePosition => _truckArtToWorld(
    Offset(
      _nozzleArtFraction.dx * _truckArtSize.width,
      _nozzleArtFraction.dy * _truckArtSize.height,
    ),
  );

  /// Where the tip of the Fire Truck's ladder is in World space at its
  /// current lift.
  Offset get ladderTip {
    final angle = _ladderFullLiftRadians * _ladderLift;
    final tipArt =
        _ladderPivotArt +
        Offset(math.cos(angle), -math.sin(angle)) * _ladderLengthArt;
    return _truckArtToWorld(tipArt);
  }

  /// The ladder's touch area in World space, covering it from down to fully
  /// raised. Only the cat tree's ladder answers a touch here.
  Rect get ladderHitRect => Rect.fromPoints(
    _truckArtToWorld(_ladderTouchArt.topLeft),
    _truckArtToWorld(_ladderTouchArt.bottomRight),
  );

  static const Size _truckArtSize = Size(260, 154);

  // Where the bottoms of the `WheelFront` and `WheelRear` circles touch the
  // ground in the `FireTruck` artboard.
  static const double _wheelGroundArtY = 144;

  /// The World y where the Fire Truck's wheels touch the ground.
  double get truckGroundY => _truckArtToWorld(
    const Offset(0, _wheelGroundArtY),
  ).dy;

  Offset _truckArtToWorld(Offset artPoint) {
    final artWidth = math.min(
      truckSize.width,
      truckSize.height * _truckArtAspect,
    );
    final scale = artWidth / _truckArtSize.width;
    final art = Rect.fromCenter(
      center: truckPosition,
      width: artWidth,
      height: _truckArtSize.height * scale,
    );
    final fromLeft = _truckFacingRight
        ? artPoint.dx
        : _truckArtSize.width - artPoint.dx;
    return Offset(art.left + fromLeft * scale, art.top + artPoint.dy * scale);
  }

  /// The Fire Truck's touch area: its display box plus a little padding.
  Rect get truckHitRect => Rect.fromCenter(
    center: truckPosition,
    width: truckSize.width + _truckHitPadding * 2,
    height: truckSize.height + _truckHitPadding * 2,
  );

  /// The Fire Station's Hotspots.
  List<Hotspot<StationHotspotKind>> get hotspots =>
      List.unmodifiable(_hotspots);

  /// Where the held water stream currently ends, or null when no finger is
  /// spraying.
  ///
  /// With several fingers down, the finger that most recently started or bent
  /// the stream owns it, and lifting that finger ends the stream.
  Offset? get streamTarget => _streamTarget;

  /// The current stage of the Rescue, or [RescuePhase.night] during
  /// Wind-Down.
  RescuePhase get rescuePhase {
    if (_isNight) return RescuePhase.night;
    return switch (_phase) {
      _RescueStage.stationTime => RescuePhase.stationTime,
      _RescueStage.dispatch => RescuePhase.dispatch,
      _RescueStage.journey => RescuePhase.journey,
      _RescueStage.rescueSite => RescuePhase.rescueSite,
      _RescueStage.returnHome => RescuePhase.returnHome,
    };
  }

  /// The Rescue Site of the Rescue under way, from Dispatch to the end of
  /// the Return, or null during Station Time.
  RescueSiteKind? get activeSite => _activeSite;

  /// The picture bubble showing what needs help, or null when none shows.
  NeedBubble? get needBubble => _needBubble;

  /// The flames on the house while the truck is at the house fire, out ones
  /// included; empty anywhere else.
  List<HouseFlame> get houseFlames => List.unmodifiable(_houseFlames);

  /// The Road Stops on the road during the Journey, in the order the truck
  /// meets them, cleared ones included; empty anywhere else.
  List<RoadStop> get roadStops => List.unmodifiable(_roadStops);

  /// Whether the Fire Truck's siren and beacon lights are on.
  bool get isSirenOn =>
      !_isNight &&
      (_phase == _RescueStage.dispatch || _phase == _RescueStage.journey);

  /// Whether the station's alarm light flashes, which it does while the
  /// alarm rings.
  bool get isAlarmLightOn => !_isNight && _phase == _RescueStage.dispatch;

  /// Whether the Fire Truck is driving, which spins its wheels.
  bool get isTruckDriving =>
      !_isNight &&
      ((_phase == _RescueStage.journey && _roadStopHoldingTruck == null) ||
          _isDrivingHome);

  bool get _isDrivingHome =>
      _phase == _RescueStage.returnHome && _returnStep == _ReturnStep.drive;

  /// Whether the Fire Truck faces right; it faces left on the way home.
  bool get isTruckFacingRight => _truckFacingRight;

  /// How far the Fire Truck's ladder is raised, from 0 (down) to 1 (up).
  double get ladderLift => _ladderLift;

  /// How dusty the Fire Truck is, from 0 (clean) to 1 (dusty). It is clean
  /// on entering the World and parks dusty after every Rescue.
  double get truckDirt => _truckDirt;

  /// Whether the station's bay door is rolled up.
  bool get isBayDoorOpen => _isBayDoorOpen;

  /// Who rides in the Fire Truck's cab.
  TruckRider get truckRider {
    final site = _activeSite;
    final riding =
        _phase == _RescueStage.returnHome &&
        (_returnStep == _ReturnStep.drive ||
            _returnStep == _ReturnStep.celebrate);
    if (site == null || !riding) return TruckRider.none;
    return switch (_rescueeKindFor(site)) {
      RescueeKind.bearCub => TruckRider.bearCub,
      RescueeKind.kitten => TruckRider.kitten,
    };
  }

  /// The rescuee standing in the World, or null when none shows, including
  /// while it rides in the cab. It sleeps at Night.
  Rescuee? get rescuee {
    final site = _activeSite;
    final placement = site == null ? null : _rescueePlacement;
    if (site == null || placement == null) return null;
    return Rescuee(
      kind: _rescueeKindFor(site),
      pose: isSleeping ? RescueePose.sleeping : placement.pose,
      position: placement.position,
    );
  }

  ({RescueePose pose, Offset position})? get _rescueePlacement =>
      switch (_phase) {
        _RescueStage.stationTime || _RescueStage.dispatch => null,
        _RescueStage.journey || _RescueStage.rescueSite => (
          pose: RescueePose.waiting,
          position: _waitingPosition,
        ),
        _RescueStage.returnHome => switch (_returnStep) {
          _ReturnStep.climbDown => (
            pose: RescueePose.walk,
            position: Offset.lerp(
              catTreeBranchRescueePosition,
              catTreeLadderFootRescueePosition,
              _seconds(_phaseElapsed) / _seconds(kittenClimbDownDuration),
            )!,
          ),
          _ReturnStep.cheer => (
            pose: RescueePose.cheer,
            position: _cheerPosition,
          ),
          _ReturnStep.drive || _ReturnStep.celebrate => null,
          _ReturnStep.wave => (
            pose: RescueePose.wave,
            position: rescueeGoodbyePosition,
          ),
          _ReturnStep.walk => (
            pose: RescueePose.walk,
            position: Offset.lerp(
              rescueeGoodbyePosition,
              rescueeWalkEndPosition,
              _seconds(_phaseElapsed) / _seconds(rescueeWalkDuration),
            )!,
          ),
        },
      };

  Offset get _waitingPosition => switch (_activeSite!) {
    RescueSiteKind.houseFire => houseWindowRescueePosition,
    RescueSiteKind.catTree => catTreeBranchRescueePosition,
  };

  Offset get _cheerPosition => switch (_activeSite!) {
    RescueSiteKind.houseFire => houseWindowRescueePosition,
    RescueSiteKind.catTree => catTreeLadderFootRescueePosition,
  };

  RescueeKind _rescueeKindFor(RescueSiteKind site) => switch (site) {
    RescueSiteKind.houseFire => RescueeKind.bearCub,
    RescueSiteKind.catTree => RescueeKind.kitten,
  };

  /// Whether the scene sleeps, which it does only at Night.
  ///
  /// A timed Wind-Down that waits for a started Rescue to finish keeps the
  /// scene awake until the rescuee's goodbye ends.
  bool get isSleeping => _isNight;

  /// Whether Quiet Mode is currently enabled.
  bool get isQuietMode => _parentSettings.quietMode;

  /// Broadcast stream of transient visual effects emitted by interactions.
  Stream<FireStationEffectEvent> get effects => _effectsController.stream;

  /// Returns whether [position] falls inside the anchored Fire Truck hit area.
  bool isTruckHit(Offset position) => truckHitRect.contains(position);

  /// Handles a raw canvas pointer down at [position] in World space.
  ///
  /// A touch on the Fire Truck or a Hotspot reacts at once and only starts
  /// spraying once it moves past [dragThreshold]. A touch anywhere else
  /// starts the held stream immediately with a spray cue, so a quick tap gives
  /// a short burst. At Night, any touch plays sleepy yawns and chimes
  /// instead.
  void handlePointerDown(int pointer, Offset position) {
    if (isSleeping) {
      _interactDuringSleep(position);
      return;
    }
    if (_pointers.containsKey(pointer)) return;
    if (_isDrivingHome) {
      _pointers[pointer] = _TrackedPointer(
        downPosition: position,
        consumed: true,
      );
      _parkAtStation();
      return;
    }

    if (_isLadderLive && ladderHitRect.contains(position)) {
      _pointers[pointer] = _TrackedPointer(
        downPosition: position,
        ladderLiftAtDown: _ladderLift,
      );
      _raiseLadderTo(_nextLadderStep);
      return;
    }
    final now = _clock.now();
    if (isTruckHit(position)) {
      _pointers[pointer] = _TrackedPointer(downPosition: position);
      _reactToTruckTap();
      return;
    }
    final roadStop = _roadStopAt(position);
    if (roadStop != null) {
      _pointers[pointer] = _TrackedPointer(downPosition: position);
      roadStop.hotspot.react(now);
      return;
    }
    final hotspot = _hotspotAt(position);
    if (hotspot != null) {
      _pointers[pointer] = _TrackedPointer(
        downPosition: position,
        hotspot: hotspot,
      );
      hotspot.react(now);
      notifyListeners();
      return;
    }
    _pointers[pointer] = _TrackedPointer(downPosition: position);
    _startStream(pointer, position, now);
  }

  void _reactToTruckTap() {
    switch (_phase) {
      case _RescueStage.stationTime:
      case _RescueStage.journey:
        _honk();
      case _RescueStage.dispatch:
        _startJourney();
      case _RescueStage.rescueSite:
      case _RescueStage.returnHome:
        break;
    }
  }

  Hotspot<StationHotspotKind>? _hotspotAt(Offset position) {
    for (final hotspot in _hotspots) {
      if (hotspot.contains(position)) return hotspot;
    }
    return null;
  }

  void _reactToHotspot(Hotspot<StationHotspotKind> hotspot) {
    switch (hotspot.kind) {
      case StationHotspotKind.cloud:
        _playHotspotCue(SoundCue.cloudPuff);
        _effectsController.add(
          FireStationEffectEvent(
            type: FireStationEffectType.cloudPuff,
            position: hotspot.position,
            subdued: isQuietMode,
          ),
        );
      case StationHotspotKind.hydrant:
        _playHotspotCue(SoundCue.hydrantSplash);
        _effectsController.add(
          FireStationEffectEvent(
            type: FireStationEffectType.hydrantFountain,
            position: hotspot.position,
            subdued: isQuietMode,
          ),
        );
      case StationHotspotKind.stationDog:
        _playHotspotCue(SoundCue.dogBark);
      case StationHotspotKind.bayDoor:
        _isBayDoorOpen = !_isBayDoorOpen;
        _playHotspotCue(SoundCue.bayDoorRoll);
      case StationHotspotKind.bell:
        _playHotspotCue(SoundCue.stationBellTap);
        if (_canBellCallAlarm) _startDispatch();
    }
  }

  bool get _canBellCallAlarm =>
      _phase == _RescueStage.stationTime && _phaseElapsed >= bellLockout;

  void _playHotspotCue(SoundCue cue) {
    final volume = _phase == _RescueStage.dispatch ? alarmDuckVolume : 1.0;
    _audio.play(cue, intensity: SoundIntensity.standard, volume: volume);
  }

  /// Handles a raw canvas pointer move at [position] in World space.
  ///
  /// A streaming pointer bends the stream to follow the finger. A pointer that
  /// began on a Hotspot turns into a stream once it moves past
  /// [dragThreshold], cancelling that Hotspot's reaction. A stream that lands
  /// on a Hotspot that is not already reacting makes it react, except the
  /// Hotspot the touch began on, until the stream has left it.
  void handlePointerMove(int pointer, Offset position) {
    final tracked = _pointers[pointer];
    if (tracked == null || tracked.consumed) return;
    final ladderLiftAtDown = tracked.ladderLiftAtDown;
    if (ladderLiftAtDown != null) {
      final raisedBy =
          (tracked.downPosition.dy - position.dy) / ladderDragTravel;
      _raiseLadderTo(ladderLiftAtDown + raisedBy);
      return;
    }
    final now = _clock.now();

    if (!tracked.isStreaming) {
      final pastThreshold =
          (position - tracked.downPosition).distance > dragThreshold;
      if (!pastThreshold) return;
      tracked.hotspot?.cancelReaction();
      _startStream(pointer, position, now);
      return;
    }

    _streamPointer = pointer;
    _streamTarget = position;
    if (_lastSprayAudioAt == null ||
        now.difference(_lastSprayAudioAt!) >= dragSprayAudioInterval) {
      _playWaterSpray(now);
    }
    _sprayHotspotAt(tracked, position, now);
    notifyListeners();
  }

  void _sprayHotspotAt(_TrackedPointer tracked, Offset position, DateTime now) {
    final touchStart = tracked.sprayExempt;
    if (touchStart != null && !touchStart.contains(position)) {
      tracked.sprayExempt = null;
    }
    final hotspot = _hotspotAt(position);
    if (hotspot == null ||
        !hotspot.kind.reactsToSpray ||
        hotspot == tracked.sprayExempt ||
        hotspot.isReacting) {
      return;
    }
    hotspot.react(now);
  }

  /// Handles a raw canvas pointer lift at [position] in World space, ending
  /// that pointer's stream.
  void handlePointerUp(int pointer, Offset position) {
    _releasePointer(pointer);
  }

  /// Handles an interrupted pointer, ending that pointer's stream.
  void handlePointerCancel(int pointer) {
    _releasePointer(pointer);
  }

  void _startStream(int pointer, Offset position, DateTime now) {
    final tracked = _pointers[pointer]!..isStreaming = true;
    _streamPointer = pointer;
    _streamTarget = position;
    _playWaterSpray(now);
    _effectsController
      ..add(
        FireStationEffectEvent(
          type: FireStationEffectType.waterStream,
          position: nozzlePosition,
          targetPosition: position,
        ),
      )
      ..add(
        FireStationEffectEvent(
          type: FireStationEffectType.waterSplash,
          position: position,
        ),
      );
    _sprayHotspotAt(tracked, position, now);
    notifyListeners();
  }

  void _releasePointer(int pointer) {
    _pointers.remove(pointer);
    if (_streamPointer != pointer) return;
    _streamPointer = null;
    _streamTarget = null;
    notifyListeners();
  }

  void _playWaterSpray(DateTime now) {
    _lastSprayAudioAt = now;
    _audio.play(SoundCue.waterSpray, intensity: SoundIntensity.standard);
  }

  void _interactDuringSleep(Offset position) {
    final cue = _nextSleepCueIsChime
        ? SoundCue.windDownChime
        : SoundCue.windDownYawn;
    _nextSleepCueIsChime = !_nextSleepCueIsChime;
    _audio.play(cue, intensity: SoundIntensity.standard);
    _effectsController.add(
      FireStationEffectEvent(
        type: FireStationEffectType.sleepyZzz,
        position: position,
      ),
    );
  }

  /// Advances the Rescue and ends timed reactions against [Clock.now].
  ///
  /// Nothing advances at Night.
  void tick() {
    final now = _clock.now();
    final elapsed = now.difference(_lastTickAt);
    _lastTickAt = now;
    if (isSleeping) return;
    for (final hotspot in _hotspots) {
      hotspot.advance(Duration.zero, now);
    }
    final cameraBefore = cameraTarget;
    _advanceRescue(elapsed);
    _keepStreamUnderFinger(cameraTarget - cameraBefore);
    _washTruck(elapsed);
  }

  bool get _isTruckParkedForWashing =>
      _phase == _RescueStage.stationTime || _phase == _RescueStage.dispatch;

  void _washTruck(Duration elapsed) {
    final target = _streamTarget;
    if (target == null || _truckDirt == 0 || !_isTruckParkedForWashing) return;
    if (!truckHitRect.contains(target)) return;
    _washSprayed += elapsed;
    while (_washSprayed >= washStepDuration && _truckDirt > 0) {
      _washSprayed -= washStepDuration;
      _truckDirt = math.max(0, _truckDirt - washDirtStep);
    }
    if (_truckDirt == 0) _sparkleClean();
    notifyListeners();
  }

  void _sparkleClean() {
    _audio.play(SoundCue.washSparkleChime, intensity: SoundIntensity.standard);
    _effectsController.add(
      FireStationEffectEvent(
        type: FireStationEffectType.washSparkle,
        position: truckPosition,
        subdued: isQuietMode,
      ),
    );
  }

  // A held finger stays still on the screen while the camera moves, so the
  // World point it sprays at moves with the camera.
  void _keepStreamUnderFinger(Offset cameraShift) {
    final target = _streamTarget;
    if (target == null || cameraShift == Offset.zero) return;
    _streamTarget = target + cameraShift;
    notifyListeners();
  }

  void _advanceRescue(Duration elapsed) {
    var remaining = elapsed;
    while (remaining > Duration.zero && !_isNight) {
      remaining = switch (_phase) {
        _RescueStage.stationTime => _advanceStationTime(remaining),
        _RescueStage.dispatch => _advanceDispatch(remaining),
        _RescueStage.journey => _advanceJourney(remaining),
        _RescueStage.rescueSite => _advanceRescueSite(remaining),
        _RescueStage.returnHome => _advanceReturn(remaining),
      };
    }
  }

  void _startJourney() {
    _enterPhase(_RescueStage.journey);
    _needBubble = null;
    _roadStops = _pickRoadStops();
    _soundSiren();
    notifyListeners();
  }

  List<RoadStop> _pickRoadStops() {
    final unpicked = [...RoadStopKind.values];
    return [
      for (final waitX in roadStopTruckWaitXs)
        RoadStop._(
          kind: unpicked.removeAt(_random.nextInt(unpicked.length)),
          truckWaitX: waitX,
          onReact: _clearRoadStop,
        ),
    ];
  }

  RoadStop? _roadStopAt(Offset position) {
    for (final stop in _roadStops) {
      if (!stop.isCleared && stop.hotspot.contains(position)) return stop;
    }
    return null;
  }

  void _clearRoadStop(Hotspot<RoadStopKind> hotspot) {
    final stop = _roadStops.singleWhere((stop) => stop.hotspot == hotspot);
    stop._state = RoadStopState.cleared;
    final (cue, reaction) = switch (stop.kind) {
      RoadStopKind.car => (
        SoundCue.carHorn,
        FireStationEffectType.carPullAside,
      ),
      RoadStopKind.redLight => (
        SoundCue.lightChangeDing,
        FireStationEffectType.redLightGreen,
      ),
      RoadStopKind.dog => (
        SoundCue.roadDogBark,
        FireStationEffectType.dogTrotOff,
      ),
    };
    _audio.play(cue, intensity: SoundIntensity.standard);
    _effectsController.add(
      FireStationEffectEvent(
        type: reaction,
        position: stop.position,
        subdued: isQuietMode,
      ),
    );
    notifyListeners();
  }

  RoadStop? get _nextBlockingRoadStop {
    for (final stop in _roadStops) {
      if (!stop.isCleared && stop.truckWaitX >= _truckX) return stop;
    }
    return null;
  }

  RoadStop? get _roadStopHoldingTruck {
    final next = _nextBlockingRoadStop;
    return next != null && next.truckWaitX == _truckX ? next : null;
  }

  double get _journeySpeed =>
      (siteTruckPosition.dx - defaultTruckPosition.dx) /
      _seconds(journeyDriveDuration);

  Duration _advanceJourney(Duration elapsed) {
    _phaseElapsed += elapsed;
    var remaining = elapsed;
    while (remaining > Duration.zero && _roadStopHoldingTruck == null) {
      final blocking = _nextBlockingRoadStop;
      final destinationX = blocking?.truckWaitX ?? siteTruckPosition.dx;
      final remainingDistance = destinationX - _truckX;
      final step = _journeySpeed * _seconds(remaining);
      if (step < remainingDistance) {
        _truckX += step;
        remaining = Duration.zero;
        break;
      }
      _truckX = destinationX;
      remaining -= _duration(remainingDistance / _journeySpeed);
      if (blocking == null) {
        _arriveAtSite();
        return remaining;
      }
    }
    final holding = _roadStopHoldingTruck;
    if (holding != null) _waitAtRoadStop(holding, remaining);
    if (_phaseElapsed >= _nextRepeatCueAt) _soundSiren();
    notifyListeners();
    return Duration.zero;
  }

  void _waitAtRoadStop(RoadStop stop, Duration elapsed) {
    stop._truckWaited += elapsed;
    if (stop._truckWaited < stop._nextNudgeAt) return;
    stop._nextNudgeAt = stop._truckWaited + helpNudgeInterval;
    stop._state = RoadStopState.nudging;
    _audio.play(SoundCue.trafficConeBeep, intensity: SoundIntensity.standard);
    _effectsController.add(
      FireStationEffectEvent(
        type: FireStationEffectType.roadStopNudge,
        position: stop.position,
        subdued: isQuietMode,
      ),
    );
  }

  void _soundSiren() {
    _nextRepeatCueAt = _phaseElapsed + sirenRepeatInterval;
    _audio.play(SoundCue.fireTruckSiren, intensity: SoundIntensity.loudAlert);
  }

  void _arriveAtSite() {
    _enterPhase(_RescueStage.rescueSite);
    _roadStops = const [];
    _sinceHelp = Duration.zero;
    _nextNudgeAt = helpNudgeDelay;
    final site = _activeSite!;
    _nextSite = switch (site) {
      RescueSiteKind.houseFire => RescueSiteKind.catTree,
      RescueSiteKind.catTree => RescueSiteKind.houseFire,
    };
    switch (site) {
      case RescueSiteKind.houseFire:
        _houseFlames = [
          for (final position in houseFlamePositions) HouseFlame._(position),
        ];
        _showNeedBubble(houseNeedBubblePosition);
      case RescueSiteKind.catTree:
        _showNeedBubble(catTreeNeedBubblePosition);
    }
    final voice = _rescueeVoiceFor(_rescueeKindFor(site));
    // The kitten's voice is the cat tree's need meow, so one meow does both.
    if (voice != _needCueFor(site)) {
      _audio.play(voice, intensity: SoundIntensity.standard);
    }
    notifyListeners();
  }

  SoundCue _rescueeVoiceFor(RescueeKind kind) => switch (kind) {
    RescueeKind.bearCub => SoundCue.bearCubVoice,
    RescueeKind.kitten => SoundCue.catMeow,
  };

  Duration _advanceRescueSite(Duration elapsed) {
    _phaseElapsed += elapsed;
    final sprayed = _sprayedFlame();
    if (sprayed != null) {
      _sprayFlame(sprayed, elapsed);
      if (_houseFlames.every((flame) => flame.isOut)) _finishSite();
      notifyListeners();
      return Duration.zero;
    }
    _sinceHelp += elapsed;
    if (_sinceHelp >= _nextNudgeAt) _nudge();
    return Duration.zero;
  }

  HouseFlame? _sprayedFlame() {
    final target = _streamTarget;
    if (target == null) return null;
    for (final flame in _houseFlames) {
      if (!flame.isOut && flame.hitRect.contains(target)) return flame;
    }
    return null;
  }

  void _sprayFlame(HouseFlame flame, Duration elapsed) {
    _sinceHelp = Duration.zero;
    _nextNudgeAt = helpNudgeDelay;
    flame._sprayed += elapsed;
    if (!flame.isOut) return;
    _effectsController.add(
      FireStationEffectEvent(
        type: FireStationEffectType.flameOut,
        position: flame.position,
        subdued: isQuietMode,
      ),
    );
  }

  bool get _isLadderLive =>
      _phase == _RescueStage.rescueSite &&
      _activeSite == RescueSiteKind.catTree;

  // A small allowance keeps a lift that is exactly on a step, after floating
  // point, counted as that step.
  int _ladderStepOf(double lift) => (lift * ladderSteps + 1e-9).floor();

  double get _nextLadderStep => (_ladderStepOf(_ladderLift) + 1) / ladderSteps;

  void _raiseLadderTo(double lift) {
    if (!_isLadderLive) return;
    final raised = math.min(1.0, lift);
    if (raised <= _ladderLift) return;
    final crossesStep = _ladderStepOf(raised) > _ladderStepOf(_ladderLift);
    _ladderLift = raised;
    _sinceHelp = Duration.zero;
    _nextNudgeAt = helpNudgeDelay;
    if (crossesStep) {
      _audio.play(SoundCue.fireTruckLadder, intensity: SoundIntensity.standard);
    }
    if (_ladderLift >= 1) _finishSite();
    notifyListeners();
  }

  void _nudge() {
    _nextNudgeAt = _sinceHelp + helpNudgeInterval;
    final bubble = _needBubble!;
    _audio.play(_needCueFor(bubble.site), intensity: SoundIntensity.standard);
    _effectsController.add(
      FireStationEffectEvent(
        type: FireStationEffectType.helpNudge,
        position: bubble.position,
        subdued: isQuietMode,
      ),
    );
  }

  void _finishSite() {
    _enterPhase(_RescueStage.returnHome);
    switch (_activeSite!) {
      case RescueSiteKind.houseFire:
        _popBubbleAndCheer();
      case RescueSiteKind.catTree:
        _startReturnStep(_ReturnStep.climbDown);
    }
  }

  void _popBubbleAndCheer() {
    final bubble = _needBubble!;
    _needBubble = null;
    _effectsController.add(
      FireStationEffectEvent(
        type: FireStationEffectType.needBubblePop,
        position: bubble.position,
        subdued: isQuietMode,
      ),
    );
    _audio.play(SoundCue.shapeHintPop, intensity: SoundIntensity.standard);
    _startReturnStep(_ReturnStep.cheer);
    _audio.play(SoundCue.rescueeCheer, intensity: SoundIntensity.standard);
    _effectsController.add(
      FireStationEffectEvent(
        type: FireStationEffectType.rescueeHearts,
        position: rescuee!.position,
        subdued: isQuietMode,
      ),
    );
  }

  void _startReturnStep(_ReturnStep step) {
    _returnStep = step;
    _phaseElapsed = Duration.zero;
    notifyListeners();
  }

  Duration _advanceReturnStep(Duration duration, void Function() next) {
    final overrun = _phaseElapsed - duration;
    if (overrun < Duration.zero) return Duration.zero;
    next();
    return overrun;
  }

  void _startDriveHome() {
    _truckFacingRight = false;
    _ladderLift = 0;
    _startReturnStep(_ReturnStep.drive);
  }

  double get _returnSpeed =>
      (siteTruckPosition.dx - defaultTruckPosition.dx) /
      _seconds(returnDriveDuration);

  Duration _advanceReturn(Duration elapsed) {
    _phaseElapsed += elapsed;
    return switch (_returnStep) {
      _ReturnStep.climbDown => _advanceClimbDown(),
      _ReturnStep.cheer => _advanceReturnStep(
        rescueeCheerDuration,
        _startDriveHome,
      ),
      _ReturnStep.drive => _advanceDriveHome(elapsed),
      _ReturnStep.celebrate => _advanceCelebration(elapsed),
      _ReturnStep.wave => _advanceReturnStep(
        rescueeWaveDuration,
        () => _startReturnStep(_ReturnStep.walk),
      ),
      _ReturnStep.walk => _advanceWalkHome(),
    };
  }

  Duration _advanceClimbDown() {
    final overrun = _advanceReturnStep(
      kittenClimbDownDuration,
      _popBubbleAndCheer,
    );
    notifyListeners();
    return overrun;
  }

  void _startGoodbye() {
    _startReturnStep(_ReturnStep.wave);
    _audio.play(
      _rescueeVoiceFor(_rescueeKindFor(_activeSite!)),
      intensity: SoundIntensity.standard,
    );
  }

  Duration _advanceWalkHome() {
    final overrun = _advanceReturnStep(rescueeWalkDuration, _startStationTime);
    if (_phase == _RescueStage.returnHome) notifyListeners();
    return overrun;
  }

  Duration _advanceDriveHome(Duration elapsed) {
    final remainingDistance = _truckX - defaultTruckPosition.dx;
    final step = _returnSpeed * _seconds(elapsed);
    if (step < remainingDistance) {
      _truckX -= step;
      notifyListeners();
      return Duration.zero;
    }
    final usedSeconds = remainingDistance / _returnSpeed;
    _parkAtStation();
    return elapsed - _duration(usedSeconds);
  }

  void _parkAtStation() {
    _truckX = defaultTruckPosition.dx;
    _truckFacingRight = true;
    _truckDirt = 1;
    _washSprayed = Duration.zero;
    _houseFlames = const [];
    _startReturnStep(_ReturnStep.celebrate);
    _audio.play(
      SoundCue.celebrationFanfare,
      intensity: SoundIntensity.standard,
    );
    _effectsController.add(
      FireStationEffectEvent(
        type: FireStationEffectType.parkingCelebration,
        position: truckPosition,
        subdued: isQuietMode,
      ),
    );
    notifyListeners();
  }

  Duration _advanceCelebration(Duration elapsed) {
    final overrun = _phaseElapsed - parkingCelebrationDuration;
    if (overrun < Duration.zero) return Duration.zero;
    _startGoodbye();
    return overrun;
  }

  void _startStationTime() {
    _enterPhase(_RescueStage.stationTime);
    _activeSite = null;
    if (_nightWaitsForRescue) {
      _enterNight();
      return;
    }
    final spread = betweenRescuesMaxWait - betweenRescuesMinWait;
    _stationWait = betweenRescuesMinWait + spread * _random.nextDouble();
    notifyListeners();
  }

  Duration _advanceStationTime(Duration elapsed) {
    final untilAlarm = _stationWait - _phaseElapsed;
    if (elapsed < untilAlarm) {
      _phaseElapsed += elapsed;
      return Duration.zero;
    }
    _startDispatch();
    return elapsed - untilAlarm;
  }

  void _startDispatch() {
    _enterPhase(_RescueStage.dispatch);
    _activeSite = _nextSite;
    _showNeedBubble(bayNeedBubblePosition);
    _ringAlarm();
    notifyListeners();
  }

  Duration _advanceDispatch(Duration elapsed) {
    _phaseElapsed += elapsed;
    if (_phaseElapsed >= _nextRepeatCueAt) {
      _ringAlarm();
    }
    return Duration.zero;
  }

  void _ringAlarm() {
    _nextRepeatCueAt = _phaseElapsed + alarmRepeatInterval;
    if (!isQuietMode) {
      _audio.play(
        SoundCue.stationAlarmBell,
        intensity: SoundIntensity.loudAlert,
      );
      return;
    }
    _audio.play(SoundCue.stationBellTap, intensity: SoundIntensity.standard);
    _effectsController.add(
      FireStationEffectEvent(
        type: FireStationEffectType.needBubblePulse,
        position: _needBubble!.position,
        subdued: true,
      ),
    );
  }

  void _showNeedBubble(Offset position) {
    final site = _activeSite!;
    _needBubble = NeedBubble(site: site, position: position);
    _audio.play(_needCueFor(site), intensity: SoundIntensity.standard);
    _effectsController.add(
      FireStationEffectEvent(
        type: FireStationEffectType.needBubbleShow,
        position: position,
        subdued: isQuietMode,
      ),
    );
  }

  SoundCue _needCueFor(RescueSiteKind site) => switch (site) {
    RescueSiteKind.houseFire => SoundCue.fireCrackle,
    RescueSiteKind.catTree => SoundCue.catMeow,
  };

  void _enterPhase(_RescueStage phase) {
    _phase = phase;
    _phaseElapsed = Duration.zero;
  }

  void _honk() {
    _audio.play(SoundCue.fireTruckHorn, intensity: SoundIntensity.standard);
    _effectsController.add(
      FireStationEffectEvent(
        type: FireStationEffectType.fireTruckHonk,
        position: truckPosition,
      ),
    );
  }

  void _handleParentSettingsChanged() {
    final windDown = _parentSettings.windDownActive;
    final windDownNow = _parentSettings.windDownTriggeredImmediately;
    final changed = windDown != _sawWindDown || windDownNow != _sawWindDownNow;
    _sawWindDown = windDown;
    _sawWindDownNow = windDownNow;
    if (!changed) return;

    if (!windDown) {
      _nightWaitsForRescue = false;
      if (_isNight) _wakeUp();
      return;
    }
    if (_isNight) return;
    if (windDownNow) {
      _enterNight();
      return;
    }
    switch (_phase) {
      case _RescueStage.stationTime:
        _enterNight();
      case _RescueStage.dispatch:
        _cancelDispatch();
        _enterNight();
      case _RescueStage.journey:
      case _RescueStage.rescueSite:
      case _RescueStage.returnHome:
        _nightWaitsForRescue = true;
    }
  }

  void _cancelDispatch() {
    _enterPhase(_RescueStage.stationTime);
    _activeSite = null;
    _needBubble = null;
  }

  void _enterNight() {
    _isNight = true;
    _nightWaitsForRescue = false;
    _lastSprayAudioAt = null;
    _pointers.clear();
    _streamPointer = null;
    _streamTarget = null;
    for (final hotspot in _hotspots) {
      hotspot.cancelReaction();
    }
    notifyListeners();
  }

  void _wakeUp() {
    _isNight = false;
    _lastTickAt = _clock.now();
    _enterPhase(_RescueStage.stationTime);
    _stationWait = firstVisitAlarmDelay;
    _activeSite = null;
    _needBubble = null;
    _truckX = defaultTruckPosition.dx;
    _truckFacingRight = true;
    _ladderLift = 0;
    _houseFlames = const [];
    _roadStops = const [];
    _returnStep = _ReturnStep.cheer;
    notifyListeners();
  }

  @override
  void dispose() {
    _parentSettings.removeListener(_handleParentSettingsChanged);
    _effectsController.close();
    super.dispose();
  }
}

double _seconds(Duration duration) =>
    duration.inMicroseconds / Duration.microsecondsPerSecond;

Duration _duration(double seconds) =>
    Duration(microseconds: (seconds * Duration.microsecondsPerSecond).round());

// Night is kept apart in `_isNight`, because a Rescue keeps its stage while
// the World sleeps.
enum _RescueStage { stationTime, dispatch, journey, rescueSite, returnHome }

enum _ReturnStep { climbDown, cheer, drive, celebrate, wave, walk }

class _TrackedPointer {
  _TrackedPointer({
    required this.downPosition,
    this.hotspot,
    this.consumed = false,
    this.ladderLiftAtDown,
  }) : sprayExempt = hotspot;

  final Offset downPosition;

  /// The ladder's lift when this touch landed on it, or null when it landed
  /// elsewhere. A ladder touch only works the ladder and never sprays.
  final double? ladderLiftAtDown;

  /// Whether this touch was used up by something else, such as skipping the
  /// drive home, so it never turns into a stream.
  final bool consumed;
  final Hotspot<StationHotspotKind>? hotspot;
  Hotspot<StationHotspotKind>? sprayExempt;
  bool isStreaming = false;
}
