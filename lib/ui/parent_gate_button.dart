import 'package:flutter/material.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ui/hold_ring_button.dart';
import 'package:playbox/ui/storybook_palette.dart';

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
    final compact = MediaQuery.sizeOf(context).height < 500;
    return HoldRingButton(
      clock: clock,
      duration: const Duration(seconds: 3),
      semanticsLabel: 'Parent Gate',
      icon: Icons.settings_rounded,
      onCompleted: onUnlocked,
      size: compact ? 32 : 76,
      iconSize: compact ? 20 : 36,
      backgroundColor: StorybookPalette.paperCream.withValues(alpha: 0.55),
      iconColor: StorybookPalette.deepWalnut.withValues(alpha: 0.7),
      ringColor: StorybookPalette.softSlate,
      ringTrackColor: StorybookPalette.deepWalnut.withValues(alpha: 0.10),
      borderColor: StorybookPalette.deepWalnut.withValues(alpha: 0.35),
      showShadow: false,
    );
  }
}
