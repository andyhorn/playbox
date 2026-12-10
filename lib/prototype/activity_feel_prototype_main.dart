import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/prototype/count_play_prototype_game.dart';
import 'package:playbox/prototype/find_activity_prototype_game.dart';
import 'package:playbox/prototype/prototype_state.dart';
import 'package:playbox/ui/home_button.dart';

/// THROWAWAY PROTOTYPE ENTRYPOINT (Ticket 11: Activity feel-test prototype).
///
/// Run on iPad or iOS Simulator:
///   fvm flutter run -t lib/prototype/activity_feel_prototype_main.dart
///
/// Validates:
/// 1. Count Play pure-drag ergonomics (2x5 grid up to 10 props, Top->Bottom vs
///    Left->Right layout, magnetic snap radius, prop size/gutter, spring-back,
///    and tap-wiggle hint motion).
/// 2. Letter Find / Number Find 3-tile pacing (Choice Tile size/gutter,
///    top-center pulsing Speaker button, Miss 1/2/3+ cues, post-voice delay,
///    and 5-prompt mini-round finale).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  runApp(const ActivityFeelPrototypeApp());
}

class ActivityFeelPrototypeApp extends StatelessWidget {
  const ActivityFeelPrototypeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Playbox v2 Feel-Test Prototype',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF0EA5E9),
      ),
      home: const _ActivityFeelPrototypeScreen(),
    );
  }
}

class _ActivityFeelPrototypeScreen extends StatefulWidget {
  const _ActivityFeelPrototypeScreen();

  @override
  State<_ActivityFeelPrototypeScreen> createState() =>
      _ActivityFeelPrototypeScreenState();
}

class _ActivityFeelPrototypeScreenState
    extends State<_ActivityFeelPrototypeScreen> {
  final PrototypeState _state = PrototypeState();
  final Clock _clock = const SystemClock();

  late FlameGame _game;
  late PrototypeStage _activeStage;
  bool _drawerOpen = false;
  bool _barCollapsed = false;

  @override
  void initState() {
    super.initState();
    _activeStage = _state.stage;
    _game = _createGame(_activeStage);
    _state.addListener(_handleStateChanged);
  }

  @override
  void dispose() {
    _state.removeListener(_handleStateChanged);
    _state.dispose();
    super.dispose();
  }

  void _handleStateChanged() {
    if (_activeStage != _state.stage) {
      _activeStage = _state.stage;
      _game = _createGame(_activeStage);
    }
    setState(() {});
  }

  FlameGame _createGame(PrototypeStage stage) {
    return switch (stage) {
      PrototypeStage.countPlay => CountPlayPrototypeGame(state: _state),
      PrototypeStage.letterFind => FindActivityPrototypeGame(
        state: _state,
        isNumberMode: false,
      ),
      PrototypeStage.numberFind => FindActivityPrototypeGame(
        state: _state,
        isNumberMode: true,
      ),
    };
  }

  void _handleHomeCompleted() {
    final nextIndex = (_state.stage.index + 1) % PrototypeStage.values.length;
    _state.setStage(PrototypeStage.values[nextIndex]);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Home button confirmed (two-tap) — cycled to ${_state.stage.label}',
        ),
        duration: const Duration(milliseconds: 1400),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final speakerEnabled = !_state.isCelebrationLocked && !_state.windDown;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: GameWidget<FlameGame>(
              key: ValueKey<PrototypeStage>(_activeStage),
              game: _game,
            ),
          ),
          // Top-left HomeButton (toddler-friendly two-tap Home widget).
          Positioned(
            top: 16,
            left: 16,
            child: SafeArea(
              child: HomeButton(
                clock: _clock,
                onReturnHome: _handleHomeCompleted,
              ),
            ),
          ),
          // Top-center pulsing Speaker button (Ticket 07 & 09 shell chrome).
          Positioned(
            top: 16,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Center(
                child: _PulsingSpeakerButton(
                  isSpeaking: _state.isSpeaking,
                  enabled: speakerEnabled,
                  onPressed: () => _state.onReplayPrompt?.call(),
                ),
              ),
            ),
          ),
          // Top-right Tune button (mirrors ParentGateButton footprint).
          Positioned(
            top: 16,
            right: 16,
            child: SafeArea(
              child: Material(
                color: _drawerOpen
                    ? const Color(0xFF0F172A)
                    : Colors.white.withValues(alpha: 0.72),
                shape: const CircleBorder(),
                elevation: 2,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => setState(() => _drawerOpen = !_drawerOpen),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: Icon(
                      _drawerOpen ? Icons.close_rounded : Icons.tune_rounded,
                      size: 28,
                      color: _drawerOpen
                          ? Colors.white
                          : const Color(0xFF334155),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_drawerOpen)
            Positioned(
              top: 84,
              right: 16,
              bottom: 92,
              child: SafeArea(child: _TuningDrawer(state: _state)),
            ),
          // Collapsible bottom Prototype Switcher & live telemetry readout.
          Positioned(
            left: 16,
            right: 16,
            bottom: 12,
            child: SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: _PrototypeBottomBar(
                  state: _state,
                  collapsed: _barCollapsed,
                  onToggleCollapsed: () =>
                      setState(() => _barCollapsed = !_barCollapsed),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PulsingSpeakerButton extends StatefulWidget {
  const _PulsingSpeakerButton({
    required this.isSpeaking,
    required this.enabled,
    required this.onPressed,
  });

  final bool isSpeaking;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  State<_PulsingSpeakerButton> createState() => _PulsingSpeakerButtonState();
}

class _PulsingSpeakerButtonState extends State<_PulsingSpeakerButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    if (widget.isSpeaking) {
      _pulseController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant _PulsingSpeakerButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSpeaking && !_pulseController.isAnimating) {
      _pulseController.repeat();
    } else if (!widget.isSpeaking && _pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.reset();
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: widget.enabled ? 1.0 : 0.28,
      duration: const Duration(milliseconds: 180),
      child: SizedBox(
        width: 108,
        height: 108,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (widget.isSpeaking)
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, _) {
                  final progress = _pulseController.value;
                  final ringSize = 72 + progress * 34;
                  final opacity = (1.0 - progress).clamp(0.0, 1.0) * 0.55;
                  return Container(
                    width: ringSize,
                    height: ringSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFF59E0B)
                            .withValues(alpha: opacity),
                        width: 4,
                      ),
                    ),
                  );
                },
              ),
            Material(
              color: const Color(0xFFFFFDF7),
              shape: const CircleBorder(
                side: BorderSide(color: Color(0xFFE2E8F0), width: 3),
              ),
              elevation: widget.enabled ? 4 : 0,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: widget.enabled ? widget.onPressed : null,
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: Icon(
                    widget.isSpeaking
                        ? Icons.volume_up_rounded
                        : Icons.volume_down_rounded,
                    size: 38,
                    color: widget.isSpeaking
                        ? const Color(0xFFD97706)
                        : const Color(0xFF1E293B),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrototypeBottomBar extends StatelessWidget {
  const _PrototypeBottomBar({
    required this.state,
    required this.collapsed,
    required this.onToggleCollapsed,
  });

  final PrototypeState state;
  final bool collapsed;
  final VoidCallback onToggleCollapsed;

  @override
  Widget build(BuildContext context) {
    if (collapsed) {
      return Material(
        color: const Color(0xDD0F172A),
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onToggleCollapsed,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.science_rounded, color: Colors.amber, size: 16),
                SizedBox(width: 6),
                Text(
                  'PROTOTYPE',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final voiceText = state.spokenCaption.isEmpty
        ? 'Idle'
        : '${state.isSpeaking ? "🔊" : "✓"} "${state.spokenCaption}"';

    return Material(
      color: const Color(0xE60F172A),
      borderRadius: BorderRadius.circular(20),
      elevation: 6,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.center,
          children: [
            SegmentedButton<PrototypeStage>(
              showSelectedIcon: false,
              style: _darkSegmentStyle(),
              segments: [
                for (final item in PrototypeStage.values)
                  ButtonSegment(value: item, label: Text(item.label)),
              ],
              selected: {state.stage},
              onSelectionChanged: (set) => state.setStage(set.first),
            ),
            SegmentedButton<FeelPreset>(
              showSelectedIcon: false,
              style: _darkSegmentStyle(),
              segments: [
                for (final preset in FeelPreset.values)
                  ButtonSegment(value: preset, label: Text(preset.label)),
              ],
              selected: {state.activePreset},
              onSelectionChanged: (set) => state.applyPreset(set.first),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'P${state.promptNumberInRound}/5  ·  $voiceText  ·  ${state.lastEvent}',
                style: const TextStyle(
                  color: Color(0xFFF8FAFC),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              onPressed: onToggleCollapsed,
              tooltip: 'Hide prototype bar for clean kid test',
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: Colors.white70,
              ),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }

  ButtonStyle _darkSegmentStyle() {
    return ButtonStyle(
      foregroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const Color(0xFF0F172A);
        }
        return Colors.white;
      }),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const Color(0xFFFDE68A);
        }
        return Colors.white.withValues(alpha: 0.08);
      }),
      visualDensity: VisualDensity.compact,
      textStyle: const WidgetStatePropertyAll(
        TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _TuningDrawer extends StatelessWidget {
  const _TuningDrawer({required this.state});

  final PrototypeState state;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xF2FFFFFF),
      borderRadius: BorderRadius.circular(24),
      elevation: 10,
      child: SizedBox(
        width: 340,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Feel-Test Tuning (Throwaway)',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'System bold font stand-in (Andika Bold 700 ships in v2 build).',
                style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 12),
              if (state.stage == PrototypeStage.countPlay) ...[
                _ChipSelector<CountPlayLayout>(
                  title: 'Count Play Layout',
                  values: CountPlayLayout.values,
                  selected: state.countPlayLayout,
                  labelOf: (v) => v.label,
                  onSelected: state.setCountPlayLayout,
                ),
                const SizedBox(height: 10),
                _ChipSelector<int>(
                  title: 'Number Range',
                  values: const [5, 10],
                  selected: state.numberRangeMax,
                  labelOf: (v) => '1–$v',
                  onSelected: state.setNumberRangeMax,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.tonal(
                      onPressed: () {
                        state.setNumberRangeMax(10);
                        state.onJumpCountTarget?.call(10);
                      },
                      child: const Text('Stress-Test N=10 (2×5)'),
                    ),
                    FilledButton.tonal(
                      onPressed: () => state.onJumpCountTarget?.call(5),
                      child: const Text('Test N=5'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _SliderRow(
                  label: 'Snap Halo Margin',
                  valueLabel: '${state.snapMargin.round()}pt',
                  value: state.snapMargin,
                  min: 20,
                  max: 160,
                  onChanged: (v) => state.updateTuning(
                    () => state.snapMargin = v,
                    event: 'Snap margin ${v.round()}pt',
                  ),
                ),
                _SliderRow(
                  label: 'Prop Size',
                  valueLabel: '${state.propSize.round()}pt',
                  value: state.propSize,
                  min: 92,
                  max: 152,
                  onChanged: (v) => state.updateTuning(
                    () => state.propSize = v,
                    event: 'Prop size ${v.round()}pt',
                  ),
                ),
                _SliderRow(
                  label: 'Grid Gutter',
                  valueLabel: '${state.gridGutter.round()}pt',
                  value: state.gridGutter,
                  min: 10,
                  max: 52,
                  onChanged: (v) => state.updateTuning(
                    () => state.gridGutter = v,
                    event: 'Grid gutter ${v.round()}pt',
                  ),
                ),
                _SliderRow(
                  label: 'Spring-Back Duration',
                  valueLabel: '${state.springBackMs}ms',
                  value: state.springBackMs.toDouble(),
                  min: 150,
                  max: 600,
                  onChanged: (v) => state.updateTuning(
                    () => state.springBackMs = v.round(),
                    event: 'Spring-back ${v.round()}ms',
                  ),
                ),
                _ChipSelector<TapWiggleStrength>(
                  title: 'Tap-Wiggle Hint Motion',
                  values: TapWiggleStrength.values,
                  selected: state.tapWiggleStrength,
                  labelOf: (v) => v.label,
                  onSelected: (v) => state.updateTuning(
                    () => state.tapWiggleStrength = v,
                    event: 'Tap-wiggle: ${v.label}',
                  ),
                ),
              ] else ...[
                if (state.stage == PrototypeStage.letterFind)
                  _ChipSelector<PrototypeLetterCase>(
                    title: 'Letter Case',
                    values: PrototypeLetterCase.values,
                    selected: state.letterCase,
                    labelOf: (v) => v.label,
                    onSelected: state.setLetterCase,
                  )
                else
                  _ChipSelector<int>(
                    title: 'Number Range',
                    values: const [5, 10],
                    selected: state.numberRangeMax,
                    labelOf: (v) => '1–$v',
                    onSelected: state.setNumberRangeMax,
                  ),
                const SizedBox(height: 10),
                _SliderRow(
                  label: 'Choice Tile Size',
                  valueLabel: '${state.tileSize.round()}pt',
                  value: state.tileSize,
                  min: 210,
                  max: 300,
                  onChanged: (v) => state.updateTuning(
                    () => state.tileSize = v,
                    event: 'Tile size ${v.round()}pt',
                  ),
                ),
                _SliderRow(
                  label: 'Tile Gutter',
                  valueLabel: '${state.tileGutter.round()}pt',
                  value: state.tileGutter,
                  min: 28,
                  max: 104,
                  onChanged: (v) => state.updateTuning(
                    () => state.tileGutter = v,
                    event: 'Tile gutter ${v.round()}pt',
                  ),
                ),
                _SliderRow(
                  label: 'Post-Voice Auto-Advance',
                  valueLabel: '${state.postVoiceDelayMs}ms',
                  value: state.postVoiceDelayMs.toDouble(),
                  min: 500,
                  max: 1500,
                  onChanged: (v) => state.updateTuning(
                    () => state.postVoiceDelayMs = v.round(),
                    event: 'Post-voice delay ${v.round()}ms',
                  ),
                ),
                _SliderRow(
                  label: 'Bounce Debounce',
                  valueLabel: '${state.bounceDebounceMs}ms',
                  value: state.bounceDebounceMs.toDouble(),
                  min: 180,
                  max: 550,
                  onChanged: (v) => state.updateTuning(
                    () => state.bounceDebounceMs = v.round(),
                    event: 'Debounce ${v.round()}ms',
                  ),
                ),
              ],
              const Divider(height: 20),
              _SliderRow(
                label: 'PaddedHitbox Padding',
                valueLabel: '+${state.hitboxPadding.round()}pt',
                value: state.hitboxPadding,
                min: 0,
                max: 50,
                onChanged: (v) => state.updateTuning(
                  () => state.hitboxPadding = v,
                  event: 'Hitbox padding +${v.round()}pt',
                ),
              ),
              SwitchListTile.adaptive(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text('Show Hitboxes & Snap Halo'),
                value: state.showDebugGuides,
                onChanged: state.setShowDebugGuides,
              ),
              SwitchListTile.adaptive(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text('Quiet Mode (~65% + calm FX)'),
                value: state.quietMode,
                onChanged: state.setQuietMode,
              ),
              SwitchListTile.adaptive(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: const Text('Wind-Down Sleep Preview'),
                value: state.windDown,
                onChanged: state.setWindDown,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () => state.onJumpToPromptFive?.call(),
                    child: const Text('Jump to Prompt 5/5'),
                  ),
                  OutlinedButton(
                    onPressed: () => state.onTriggerIdleNudge?.call(),
                    child: const Text('Preview Idle Nudge'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF334155),
              ),
            ),
            Text(
              valueLabel,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0284C7),
              ),
            ),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _ChipSelector<T> extends StatelessWidget {
  const _ChipSelector({
    required this.title,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
  });

  final String title;
  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final value in values)
              ChoiceChip(
                label: Text(labelOf(value)),
                selected: value == selected,
                onSelected: (_) => onSelected(value),
              ),
          ],
        ),
      ],
    );
  }
}
