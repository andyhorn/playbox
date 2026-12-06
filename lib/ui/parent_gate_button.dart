import 'package:flutter/material.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ui/hold_ring_button.dart';

/// Subtle top-right gear button requiring a 3.0s hold to open Parent Corner.
class ParentGateButton extends StatelessWidget {
  const ParentGateButton({
    super.key,
    required this.clock,
    required this.onUnlocked,
  });

  final Clock clock;
  final VoidCallback onUnlocked;

  @override
  Widget build(BuildContext context) {
    return HoldRingButton(
      clock: clock,
      duration: const Duration(seconds: 3),
      semanticsLabel: 'Parent Gate',
      icon: Icons.settings_rounded,
      onCompleted: onUnlocked,
      size: 56,
      iconSize: 26,
      backgroundColor: Colors.white.withValues(alpha: 0.45),
      iconColor: const Color(0xFF455A64).withValues(alpha: 0.78),
      ringColor: const Color(0xFF546E7A),
      ringTrackColor: Colors.black.withValues(alpha: 0.06),
      showShadow: false,
    );
  }
}
