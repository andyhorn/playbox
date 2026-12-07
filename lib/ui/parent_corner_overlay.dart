import 'package:flutter/material.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ui/storybook_palette.dart';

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
    final theme = _parentCornerTheme(Theme.of(context));

    return Theme(
      data: theme,
      child: Material(
        color: StorybookPalette.deepWalnut.withValues(alpha: 0.45),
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
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: const [
                        BoxShadow(
                          color: StorybookPalette.birchLedge,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Material(
                      color: StorybookPalette.warmParchment,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                        side: BorderSide(
                          color: StorybookPalette.deepWalnut.withValues(
                            alpha: 0.5,
                          ),
                          width: 2,
                        ),
                      ),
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
            ),
          ],
        ),
      ),
    );
  }
}

ThemeData _parentCornerTheme(ThemeData base) {
  final trackTint = StorybookPalette.deepWalnut.withValues(alpha: 0.2);
  final walnutButton = ButtonStyle(
    foregroundColor: const WidgetStatePropertyAll(StorybookPalette.deepWalnut),
  );
  return base.copyWith(
    dividerTheme: DividerThemeData(color: trackTint),
    iconTheme: const IconThemeData(color: StorybookPalette.deepWalnut),
    listTileTheme: const ListTileThemeData(
      iconColor: StorybookPalette.deepWalnut,
    ),
    iconButtonTheme: IconButtonThemeData(style: walnutButton),
    sliderTheme: base.sliderTheme.copyWith(
      activeTrackColor: StorybookPalette.terracottaRed,
      thumbColor: StorybookPalette.terracottaRed,
      inactiveTrackColor: trackTint,
      overlayColor: StorybookPalette.terracottaRed.withValues(alpha: 0.12),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: StorybookPalette.deepWalnut,
        side: const BorderSide(color: StorybookPalette.terracottaRed),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: StorybookPalette.deepWalnut,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: StorybookPalette.birchWood,
        foregroundColor: StorybookPalette.deepWalnut,
      ),
    ),
  );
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
              color: StorybookPalette.deepWalnut,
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
            const Icon(Icons.volume_up_rounded),
            const SizedBox(width: 12),
            const Text(
              'Master Volume',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: StorybookPalette.deepWalnut,
              ),
            ),
            const Spacer(),
            Text(
              '${(settings.masterVolume * 100).round()}%',
              style: const TextStyle(
                fontSize: 15,
                color: StorybookPalette.deepWalnut,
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
      key: const ValueKey('quietModeSwitch'),
      contentPadding: EdgeInsets.zero,
      activeThumbColor: StorybookPalette.paperCream,
      activeTrackColor: StorybookPalette.terracottaRed,
      inactiveThumbColor: StorybookPalette.softSlate,
      inactiveTrackColor: StorybookPalette.deepWalnut.withValues(alpha: 0.12),
      secondary: const Icon(Icons.notifications_off_rounded),
      title: const Text(
        'Quiet Mode',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: StorybookPalette.deepWalnut,
        ),
      ),
      subtitle: const Text(
        'Silences loud sirens while keeping soft chimes',
        style: TextStyle(color: StorybookPalette.deepWalnut),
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
            color: StorybookPalette.deepWalnut,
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
                  color: StorybookPalette.softSlate,
                ),
                const SizedBox(width: 8),
                Text(
                  'Wind-Down in ${_formatDuration(remaining)}',
                  style: const TextStyle(
                    color: StorybookPalette.deepWalnut,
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
        color: StorybookPalette.paperCream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: StorybookPalette.deepWalnut.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.nights_stay_rounded,
            color: StorybookPalette.softSlate,
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Wind-Down is active',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: StorybookPalette.deepWalnut,
              ),
            ),
          ),
          FilledButton(onPressed: onWakeUp, child: const Text('Wake Up')),
        ],
      ),
    );
  }
}
