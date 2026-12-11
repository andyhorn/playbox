// PROTOTYPE, throwaway, for the wayfinder ticket "Journey feel" (round 2:
// A Watch, C Hold to go, D Tap to rev, with road stops). Never merged.
//
// Adapted from the prototype skill's UI branch: Flutter has no `?variant=`
// URL, so this is its own entrypoint, and the variant switcher hides behind
// long holds in the top corners so the child can't flip it.
//
// Run: fvm flutter run -t lib/prototype/journey_feel_main.dart -d <device>
// Add --dart-define=JOURNEY_AUTO_DISPATCH=true to skip the Dispatch tap.
//
// Parent controls:
// - Hold the top-left pill for 1.5 s: next variant (A Watch, C Hold to go, D Tap to rev).
// - Hold the top-right pill for 1.5 s: toggle idle mode (wait + sirens, creep) and restart.
// Each finished or abandoned run prints a `[journey-feel]` line to the console.

import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:playbox/ports/bundled_audio_port.dart';
import 'package:playbox/prototype/journey_feel_game.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: JourneyFeelPrototype(),
    ),
  );
}

/// Hosts the Journey prototype with hidden parent controls.
class JourneyFeelPrototype extends StatefulWidget {
  /// Creates the prototype screen.
  const JourneyFeelPrototype({super.key});

  @override
  State<JourneyFeelPrototype> createState() => _JourneyFeelPrototypeState();
}

class _JourneyFeelPrototypeState extends State<JourneyFeelPrototype> {
  final JourneyFeelGame _game = JourneyFeelGame(
    audio: const BundledAudioPort(),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) =>
                  _game.handlePointerDown(e.pointer, e.localPosition),
              onPointerMove: (e) =>
                  _game.handlePointerMove(e.pointer, e.localPosition),
              onPointerUp: (e) =>
                  _game.handlePointerUp(e.pointer, e.localPosition),
              onPointerCancel: (e) => _game.handlePointerCancel(e.pointer),
              child: GameWidget<JourneyFeelGame>(game: _game),
            ),
          ),
          Positioned(
            top: 12,
            left: 12,
            child: ParentHoldPill(
              onHold: _game.cycleVariant,
              child: ValueListenableBuilder<String>(
                valueListenable: _game.readout,
                builder: (context, value, _) => Text(value),
              ),
            ),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: ParentHoldPill(
              onHold: _game.toggleIdleMode,
              child: const Text('idle mode'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small translucent pill that fires [onHold] after a 1.5 s press.
class ParentHoldPill extends StatefulWidget {
  /// Creates a pill showing [child] that fires [onHold] on a long press.
  const ParentHoldPill({super.key, required this.onHold, required this.child});

  /// Called once the press has been held long enough.
  final VoidCallback onHold;

  /// The pill's label.
  final Widget child;

  @override
  State<ParentHoldPill> createState() => _ParentHoldPillState();
}

class _ParentHoldPillState extends State<ParentHoldPill> {
  Timer? _timer;
  bool _pressed = false;

  void _start() {
    setState(() => _pressed = true);
    _timer = Timer(const Duration(milliseconds: 1500), () {
      HapticFeedback.mediumImpact();
      widget.onHold();
      _stop();
    });
  }

  void _stop() {
    _timer?.cancel();
    if (mounted) {
      setState(() => _pressed = false);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _start(),
      onPointerUp: (_) => _stop(),
      onPointerCancel: (_) => _stop(),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _pressed ? const Color(0xCC1F2933) : const Color(0x661F2933),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: DefaultTextStyle(
            style: const TextStyle(color: Colors.white, fontSize: 13),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
