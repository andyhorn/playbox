import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/camera.dart';
import 'package:flame/components.dart';
import 'package:playbox/flame/world_stage_primitives.dart' as stage;

/// Returns the zoom that makes the virtual stage cover a widget of [widgetSize].
///
/// The stage is scaled uniformly until both sides are filled, so the longer
/// side of a wide widget crops a little of the stage's top and bottom instead
/// of leaving letterbox strips.
double coverStageZoom(
  Size widgetSize, {
  Size virtualSize = stage.worldStageVirtualSize,
}) {
  return math.max(
    widgetSize.width / virtualSize.width,
    widgetSize.height / virtualSize.height,
  );
}

/// Creates a camera that keeps the stage centred and fills the whole widget.
///
/// The owning game must call [applyCoverStageZoom] from `onGameResize`.
CameraComponent createCoverStageCamera({
  Size virtualSize = stage.worldStageVirtualSize,
}) {
  return CameraComponent(
    viewport: MaxViewport(),
    viewfinder: Viewfinder()
      ..anchor = Anchor.center
      ..position = Vector2(virtualSize.width / 2, virtualSize.height / 2),
  );
}

/// Zooms [camera] so the stage covers a widget of [widgetSize].
void applyCoverStageZoom(
  CameraComponent camera,
  Vector2 widgetSize, {
  Size virtualSize = stage.worldStageVirtualSize,
}) {
  camera.viewfinder.zoom = coverStageZoom(
    Size(widgetSize.x, widgetSize.y),
    virtualSize: virtualSize,
  );
}

/// Maps a virtual stage [point] into widget-local coordinates for a cover camera.
Offset fromCoverStageOffset(
  Size widgetSize,
  Offset point, {
  Size virtualSize = stage.worldStageVirtualSize,
}) {
  final zoom = coverStageZoom(widgetSize, virtualSize: virtualSize);
  final offsetX = (widgetSize.width - virtualSize.width * zoom) / 2;
  final offsetY = (widgetSize.height - virtualSize.height * zoom) / 2;
  return Offset(offsetX + point.dx * zoom, offsetY + point.dy * zoom);
}
