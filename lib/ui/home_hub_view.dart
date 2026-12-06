import 'package:flutter/material.dart';
import 'package:playbox/worlds/world_assets.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Icon-only launch gallery displaying large picture cards for each World.
class HomeHubView extends StatelessWidget {
  const HomeHubView({
    super.key,
    required this.worlds,
    required this.onSelectWorld,
  });

  final List<WorldDefinition> worlds;
  final ValueChanged<WorldId> onSelectWorld;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8E7),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 32),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < worlds.length; i++) ...[
                  if (i > 0) const SizedBox(width: 40),
                  Expanded(
                    child: _WorldPictureCard(
                      world: worlds[i],
                      onTap: () => onSelectWorld(worlds[i].id),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WorldPictureCard extends StatelessWidget {
  const _WorldPictureCard({
    required this.world,
    required this.onTap,
  });

  final WorldDefinition world;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: world.accessibilityLabel,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 380),
        child: AspectRatio(
          aspectRatio: 1.25,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(36),
              child: Ink(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(36),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      world.skyColor,
                      world.groundColor,
                    ],
                    stops: const [0.68, 0.68],
                  ),
                  border: Border.all(color: Colors.white, width: 6),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.14),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final badgeSize = (constraints.maxHeight * 0.68)
                        .clamp(96.0, 260.0);
                    return Center(
                      child: Container(
                        width: badgeSize,
                        height: badgeSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.14),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Image.asset(
                          WorldAssets.homeCardImageAsset(world.id),
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                          excludeFromSemantics: true,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
