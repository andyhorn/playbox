import 'package:flutter/material.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ui/hold_ring_button.dart';

/// Top-left Home return button requiring a continuous 0.8s press-and-hold.
class HomeHoldButton extends StatelessWidget {
  const HomeHoldButton({
    super.key,
    required this.clock,
    required this.onReturnHome,
  });

  final Clock clock;
  final VoidCallback onReturnHome;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 500;
    return HoldRingButton(
      clock: clock,
      duration: const Duration(milliseconds: 800),
      semanticsLabel: 'Home',
      icon: Icons.home_rounded,
      onCompleted: onReturnHome,
      size: compact ? 44 : 88,
      iconSize: compact ? 26 : 42,
    );
  }
}
