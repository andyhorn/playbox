import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ui/storybook_palette.dart';
import 'package:playbox/ui/two_tap_confirm_button.dart';

/// Top-left toddler-friendly Home button using tap-to-arm, tap-again-to-return.
///
/// The first tap lights up the button in warm marigold with a terracotta
/// countdown ring and gentle bounce for [armDuration]. A second tap within that
/// window returns to the Home Hub, while a single accidental touch disarms
/// harmlessly without interrupting play.
class HomeButton extends StatelessWidget {
  /// Creates a two-tap Home return button backed by [clock].
  const HomeButton({
    super.key,
    required this.clock,
    required this.onReturnHome,
    this.armDuration = defaultArmDuration,
  });

  /// Default time window in which a second tap confirms returning home.
  static const Duration defaultArmDuration = Duration(seconds: 3);

  /// Clock driving the armed countdown ring and expiration.
  final Clock clock;

  /// Called when the player confirms returning to the Home Hub.
  final VoidCallback onReturnHome;

  /// How long the button stays armed after the first tap.
  final Duration armDuration;

  static const double _faceOpacity = 0xEB / 0xFF;
  static const double _trackOpacity = 0x1A / 0xFF;
  static const double _ringGap = 4;
  static const double _ringStroke = 8;
  static const double _releaseSlop = 16;
  static const double _pulsePeriodSeconds = 0.75;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 500;
    final faceSize = compact ? 44.0 : 88.0;
    final iconSize = compact ? 26.0 : 42.0;
    final outerSize = faceSize + 2 * (_ringGap + _ringStroke);

    final features = View.of(context).platformDispatcher.accessibilityFeatures;
    final reduceMotion = features.reduceMotion || features.disableAnimations;

    final trackColor = StorybookPalette.deepWalnut.withValues(
      alpha: _trackOpacity,
    );

    return TwoTapConfirmButton(
      clock: clock,
      armDuration: armDuration,
      onConfirmed: onReturnHome,
      hitSize: outerSize,
      releaseSlop: _releaseSlop,
      semanticsLabel: 'Home',
      armedHint: 'Tap again to return home',
      idleHint: 'Tap twice to return home',
      builder: (context, state) {
        final armed = state.isArmed;
        final pressed = state.isPressed;
        final faceColor = switch ((armed, pressed)) {
          (true, true) => StorybookPalette.terracottaRed,
          (true, false) => StorybookPalette.marigoldOchre,
          (false, true) => StorybookPalette.birchWood,
          (false, false) => StorybookPalette.paperCream.withValues(
              alpha: _faceOpacity,
            ),
        };
        final iconColor = armed && pressed
            ? StorybookPalette.paperCream
            : StorybookPalette.deepWalnut;

        final double scale;
        if (armed && !reduceMotion && !pressed) {
          final elapsedSeconds =
              state.elapsed.inMicroseconds / Duration.microsecondsPerSecond;
          scale = 1.03 +
              0.04 *
                  math.cos(elapsedSeconds * 2 * math.pi / _pulsePeriodSeconds);
        } else {
          scale = 1.0;
        }

        final pressOffsetY = pressed ? 2.0 : 0.0;
        final ledgeOffsetY = pressed ? 1.0 : 3.0;

        return Transform.scale(
          scale: scale,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.translate(
                offset: Offset(0, pressOffsetY),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: faceColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: StorybookPalette.deepWalnut,
                      width: 2.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: StorybookPalette.birchLedge,
                        offset: Offset(0, ledgeOffsetY),
                      ),
                      if (armed && !pressed)
                        BoxShadow(
                          color: StorybookPalette.marigoldOchre.withValues(
                            alpha: 0.45,
                          ),
                          blurRadius: 14,
                          spreadRadius: 2,
                        ),
                    ],
                  ),
                  child: SizedBox(width: faceSize, height: faceSize),
                ),
              ),
              SizedBox(
                width: outerSize,
                height: outerSize,
                child: CircularProgressIndicator(
                  value: state.remainingProgress,
                  strokeWidth: _ringStroke,
                  strokeAlign: CircularProgressIndicator.strokeAlignInside,
                  backgroundColor: trackColor,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    StorybookPalette.terracottaRed,
                  ),
                ),
              ),
              Transform.translate(
                offset: Offset(0, pressOffsetY),
                child: Icon(
                  Icons.home_rounded,
                  size: iconSize,
                  color: iconColor,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
