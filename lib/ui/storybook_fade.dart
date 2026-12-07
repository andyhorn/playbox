import 'package:flutter/widgets.dart';

/// Total length of the warm-cream fade between the Home Hub and a World.
const Duration kStorybookFadeDuration = Duration(milliseconds: 480);

/// Fades a screen in or out of the storybook switcher and gates its input.
///
/// Extends [AnimatedWidget] so the pointer and semantics gates follow the
/// animation's status as well as its value.
class StorybookFadeTransition extends AnimatedWidget {
  /// Creates a fade for [child] driven by [animation].
  const StorybookFadeTransition({
    super.key,
    required this.animation,
    required this.child,
  }) : super(listenable: animation);

  /// Animation driving the fade; its status gates input and semantics.
  final Animation<double> animation;

  /// Screen being faded.
  final Widget child;

  /// Stable `AnimatedSwitcher.transitionBuilder` that wraps [child] in this fade.
  static Widget transitionBuilder(Widget child, Animation<double> animation) {
    return StorybookFadeTransition(animation: animation, child: child);
  }

  @override
  Widget build(BuildContext context) {
    final status = animation.status;
    final isOutgoing =
        status == AnimationStatus.reverse ||
        status == AnimationStatus.dismissed;
    final interactive = !isOutgoing && animation.value >= 0.5;

    return ExcludeSemantics(
      excluding: isOutgoing,
      child: IgnorePointer(
        ignoring: !interactive,
        child: FadeTransition(opacity: animation, child: child),
      ),
    );
  }
}
