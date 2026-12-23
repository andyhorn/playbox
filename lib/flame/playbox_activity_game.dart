import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/activities/activity_typography.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/flame/cover_stage_camera.dart';
import 'package:playbox/flame/wind_down_fade.dart';
import 'package:playbox/flame/world_stage_primitives.dart';
import 'package:playbox/ports/audio_port.dart';

/// Shared `1366×1024` Flame stage shell for Playbox v2 Letters & Numbers Activities.
///
/// Manages the fixed-resolution camera, daytime-to-nighttime Wind-Down fade
/// (`Nightness 0 → 1`), starry [NightSkyComponent] + [SleepAtmosphereComponent],
/// and gentle sleepy tap reactions when resting.
class PlayboxActivityGame extends FlameGame {
  /// Creates an Activity Flame game backed by [activity], [parentSettings], and [audio].
  PlayboxActivityGame({
    required this.activity,
    required this.parentSettings,
    required this.audio,
    this._isSleepingOverride,
    this.smokeTestGlyph = '4',
    this.renderDefaultSmokeStage = true,
  }) {
    _windDownFade = WindDownFade(isSleeping: () => isSleeping);
    camera = createCoverStageCamera(
      virtualSize: Size(activity.virtualWidth, activity.virtualHeight),
    );
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    applyCoverStageZoom(
      camera,
      size,
      virtualSize: Size(activity.virtualWidth, activity.virtualHeight),
    );
  }

  /// Metadata and storybook palette for this Activity.
  final ActivityDefinition activity;

  /// App-wide Parent Corner settings driving Quiet Mode and Wind-Down.
  final ParentSettingsController parentSettings;

  /// Routed audio port for Activity chimes and Wind-Down sleep cues.
  final AudioPort audio;

  /// Glyph displayed on the default smoke-test card (defaults to open-top `4`).
  final String smokeTestGlyph;

  /// Whether to mount the default smoke-test glyph card when no subclass stage is active.
  final bool renderDefaultSmokeStage;

  final bool Function()? _isSleepingOverride;
  late final WindDownFade _windDownFade;
  bool _nextSleepCueIsYawn = true;

  /// Whether the Activity stage is currently sleeping for Wind-Down.
  bool get isSleeping =>
      _isSleepingOverride?.call() ?? parentSettings.windDownActive;

  /// Eased Wind-Down Nightness (`0.0` = bright day, `1.0` = full night).
  double get nightness => _windDownFade.nightness;

  @override
  Color backgroundColor() =>
      Color.lerp(activity.backdropColor, nightSkyColor, nightness) ??
      activity.backdropColor;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final viewportSize = Size(activity.virtualWidth, activity.virtualHeight);

    await world.add(
      _ActivityBackdropComponent(
        viewportSize: viewportSize,
        dayBackdropColor: activity.backdropColor,
        dayGroundColor: activity.groundColor,
        nightness: () => nightness,
      )..priority = -10,
    );

    if (renderDefaultSmokeStage) {
      await world.add(
        _SmokeTestGlyphCard(
          glyph: smokeTestGlyph,
          borderColor: activity.primaryColor,
          nightness: () => nightness,
        )
          ..position = Vector2(
            activity.virtualWidth / 2,
            activity.virtualHeight * 0.53,
          )
          ..priority = 10,
      );
    }

    await world.add(
      NightSkyComponent(
        viewportSize: viewportSize,
        opacity: () => nightness,
      )..priority = 90,
    );
    await world.add(
      SleepAtmosphereComponent(
        viewportSize: viewportSize,
        nightness: () => nightness,
      )..priority = 95,
    );
  }

  @override
  void update(double dt) {
    _windDownFade.advance(dt);
    super.update(dt);
  }

  /// Handles a Flutter pointer-down event in widget-local coordinates.
  void handleStagePointerDown(int pointerId, Offset widgetPosition) {
    handlePointerDown(widgetPosition);
  }

  /// Handles a Flutter pointer-move event in widget-local coordinates.
  void handleStagePointerMove(int pointerId, Offset widgetPosition) {}

  /// Handles a Flutter pointer-up event in widget-local coordinates.
  void handleStagePointerUp(int pointerId, Offset widgetPosition) {}

  /// Handles a Flutter pointer-cancel event.
  void handleStagePointerCancel(int pointerId) {}

  /// Handles a Flutter pointer-down event in widget-local coordinates.
  void handlePointerDown(Offset widgetPosition) {
    handleTapAtVirtualPosition(toWorldStageOffset(camera, widgetPosition));
  }

  /// Handles a tap in virtual `1366×1024` stage coordinates.
  void handleTapAtVirtualPosition(Offset virtualPoint) {
    if (isSleeping) {
      final cue = _nextSleepCueIsYawn
          ? SoundCue.windDownYawn
          : SoundCue.windDownChime;
      _nextSleepCueIsYawn = !_nextSleepCueIsYawn;
      audio.play(cue, intensity: SoundIntensity.standard);
      addCappedParticle(
        world,
        createSleepyZzzParticles(origin: virtualPoint)..priority = 100,
      );
      return;
    }
    onAwakeTap(virtualPoint);
  }

  /// Hook for Activity subclasses to react to taps while awake.
  void onAwakeTap(Offset virtualPoint) {}
}

class _ActivityBackdropComponent extends Component {
  _ActivityBackdropComponent({
    required this.viewportSize,
    required this.dayBackdropColor,
    required this.dayGroundColor,
    required this.nightness,
  });

  final Size viewportSize;
  final Color dayBackdropColor;
  final Color dayGroundColor;
  final double Function() nightness;

  @override
  void render(Canvas canvas) {
    final n = nightness().clamp(0.0, 1.0);
    final skyColor =
        Color.lerp(dayBackdropColor, nightSkyColor, n) ?? dayBackdropColor;
    final groundColor = Color.lerp(
          dayGroundColor,
          dimGroundForWindDown(dayGroundColor),
          n,
        ) ??
        dayGroundColor;

    final skyPaint = Paint()..color = skyColor;
    canvas.drawRect(
      Rect.fromLTWH(0, 0, viewportSize.width, viewportSize.height),
      skyPaint,
    );

    final groundHeight = viewportSize.height * 0.24;
    final groundRect = Rect.fromLTWH(
      0,
      viewportSize.height - groundHeight,
      viewportSize.width,
      groundHeight,
    );
    canvas.drawRect(groundRect, Paint()..color = groundColor);
  }
}

class _SmokeTestGlyphCard extends PositionComponent {
  _SmokeTestGlyphCard({
    required this.glyph,
    required this.borderColor,
    required this.nightness,
  }) : super(size: Vector2.all(260), anchor: Anchor.center);

  final String glyph;
  final Color borderColor;
  final double Function() nightness;

  late final TextPaint _glyphPaint = ActivityTypography.flameTextPaint(
    fontSize: 144,
  );

  @override
  void render(Canvas canvas) {
    final n = nightness().clamp(0.0, 1.0);
    final rect = RRect.fromRectAndRadius(
      Offset.zero & Size(size.x, size.y),
      const Radius.circular(32),
    );
    final faceColor = Color.lerp(
          ActivityTypography.tileFaceColor,
          const Color(0xFF1E293B),
          n * 0.72,
        ) ??
        ActivityTypography.tileFaceColor;
    final strokeColor = Color.lerp(
          borderColor,
          const Color(0xFF334155),
          n * 0.72,
        ) ??
        borderColor;

    canvas.drawRRect(rect, Paint()..color = faceColor);
    canvas.drawRRect(
      rect,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );

    _glyphPaint.render(
      canvas,
      glyph,
      Vector2(size.x / 2, size.y / 2),
      anchor: Anchor.center,
    );
  }
}
