import 'package:flutter/material.dart';

/// Top-center pulsing Speaker button for replaying spoken Activity Prompts.
///
/// Radiates a gentle amber ring while [isSpeaking] is true and dims cleanly
/// when disabled (for example, during Wind-Down sleep).
class SpeakerButton extends StatefulWidget {
  /// Creates a pulsing Speaker replay button.
  const SpeakerButton({
    super.key,
    required this.isSpeaking,
    required this.enabled,
    required this.onPressed,
    this.semanticLabel = 'Replay prompt',
  });

  /// Whether a spoken Prompt is currently playing.
  final bool isSpeaking;

  /// Whether tapping the button is currently allowed.
  final bool enabled;

  /// Invoked when the child taps the Speaker button while [enabled].
  final VoidCallback onPressed;

  /// Screen-reader and test-harness accessibility label.
  final String semanticLabel;

  @override
  State<SpeakerButton> createState() => _SpeakerButtonState();
}

class _SpeakerButtonState extends State<SpeakerButton>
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
  void didUpdateWidget(covariant SpeakerButton oldWidget) {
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
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.semanticLabel,
      excludeSemantics: true,
      child: AnimatedOpacity(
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
                      color: const Color(0xFF1E293B),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
