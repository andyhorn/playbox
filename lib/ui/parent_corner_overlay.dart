import 'package:flutter/material.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';

/// Parent-only settings overlay for Master Volume, Quiet Mode, and Wind-Down.
class ParentCornerOverlay extends StatelessWidget {
  const ParentCornerOverlay({
    super.key,
    required this.settings,
    required this.onClose,
  });

  final ParentSettingsController settings;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.52),
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onClose,
            ),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Material(
                  color: const Color(0xFFFFFDF7),
                  elevation: 12,
                  borderRadius: BorderRadius.circular(28),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: ListenableBuilder(
                      listenable: settings,
                      builder: (context, _) {
                        return SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _ParentCornerHeader(onClose: onClose),
                              const SizedBox(height: 16),
                              _MasterVolumeSection(settings: settings),
                              const Divider(height: 24),
                              _QuietModeToggle(settings: settings),
                              const Divider(height: 24),
                              _WindDownSection(settings: settings),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ParentCornerHeader extends StatelessWidget {
  const _ParentCornerHeader({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Parent Corner',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: Color(0xFF263238),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Close Parent Corner',
          onPressed: onClose,
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    );
  }
}

class _MasterVolumeSection extends StatelessWidget {
  const _MasterVolumeSection({required this.settings});

  final ParentSettingsController settings;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            const Icon(
              Icons.volume_up_rounded,
              color: Color(0xFF455A64),
            ),
            const SizedBox(width: 12),
            const Text(
              'Master Volume',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFF263238),
              ),
            ),
            const Spacer(),
            Text(
              '${(settings.masterVolume * 100).round()}%',
              style: const TextStyle(
                fontSize: 15,
                color: Color(0xFF546E7A),
              ),
            ),
          ],
        ),
        Slider(
          value: settings.masterVolume,
          min: 0.0,
          max: 1.0,
          label: 'Master Volume',
          onChanged: settings.setMasterVolume,
        ),
      ],
    );
  }
}

class _QuietModeToggle extends StatelessWidget {
  const _QuietModeToggle({required this.settings});

  final ParentSettingsController settings;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      secondary: const Icon(
        Icons.notifications_off_rounded,
        color: Color(0xFF455A64),
      ),
      title: const Text(
        'Quiet Mode',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: Color(0xFF263238),
        ),
      ),
      subtitle: const Text(
        'Silences loud sirens while keeping soft chimes',
      ),
      value: settings.quietMode,
      onChanged: settings.setQuietMode,
    );
  }
}

class _WindDownSection extends StatelessWidget {
  const _WindDownSection({required this.settings});

  static const List<int> _presetMinutes = [10, 15, 20];

  final ParentSettingsController settings;

  @override
  Widget build(BuildContext context) {
    final remaining = settings.windDownRemaining;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Wind-Down',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Color(0xFF263238),
          ),
        ),
        const SizedBox(height: 12),
        if (settings.windDownActive)
          _ActiveWindDownBanner(onWakeUp: settings.wakeUp)
        else ...[
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final minutes in _presetMinutes)
                OutlinedButton(
                  onPressed: () =>
                      settings.startWindDown(Duration(minutes: minutes)),
                  child: Text('$minutes min'),
                ),
              FilledButton.tonal(
                onPressed: settings.triggerWindDownNow,
                child: const Text('Sleep Now'),
              ),
            ],
          ),
          if (remaining != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.bedtime_rounded,
                  size: 18,
                  color: Color(0xFF546E7A),
                ),
                const SizedBox(width: 8),
                Text(
                  'Wind-Down in ${_formatDuration(remaining)}',
                  style: const TextStyle(
                    color: Color(0xFF455A64),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: settings.cancelWindDown,
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }

  static String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds.clamp(0, 86400);
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }
}

class _ActiveWindDownBanner extends StatelessWidget {
  const _ActiveWindDownBanner({required this.onWakeUp});

  final VoidCallback onWakeUp;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFE8EAF6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.nights_stay_rounded,
            color: Color(0xFF283593),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Wind-Down is active',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF1A237E),
              ),
            ),
          ),
          FilledButton(
            onPressed: onWakeUp,
            child: const Text('Wake Up'),
          ),
        ],
      ),
    );
  }
}
