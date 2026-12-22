import 'dart:ui';

import 'package:playbox/flame/night_tint.dart';

/// Region of the stage where Wind-Down stars may appear, in stage pixels.
///
/// Measured for the earlier single-screen backdrop and not re-measured over
/// the painted map and Alarm scenes.
const Rect fireStationOpenSky = Rect.fromLTRB(0, 0, 960, 180);

/// Colour the Fire Station backdrop is modulated toward at full Wind-Down.
const Color fireStationNightTint = Color(0xFF4A5A7A);

/// Returns the [Paint] that dims the Fire Station backdrop by [nightness].
Paint fireStationBackdropPaint(double nightness) =>
    nightTintPaint(nightness, fireStationNightTint);
