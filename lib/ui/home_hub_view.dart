import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:playbox/worlds/world_assets.dart';
import 'package:playbox/worlds/world_definition.dart';

/// Icon-only launch gallery displaying large picture tiles for each destination.
class HomeHubView extends StatelessWidget {
  /// Creates a Home Hub gallery showing [worlds] and firing [onSelectWorld] on tap.
  const HomeHubView({
    super.key,
    required this.worlds,
    required this.onSelectWorld,
  });

  /// Ordered Playbox Worlds and Activities displayed as icon-only picture tiles.
  final List<WorldDefinition> worlds;

  /// Callback invoked when the child taps a destination picture tile.
  final ValueChanged<WorldId> onSelectWorld;

  static const double _cardAspectRatio = 1.25;

  @override
  Widget build(BuildContext context) {
    final topRowCount = worlds.length <= 3
        ? worlds.length
        : (worlds.length + 1) ~/ 2;
    final topRow = worlds.sublist(0, topRowCount);
    final bottomRow = worlds.sublist(topRowCount);

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8E7),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isCompact =
                constraints.maxHeight < 520 || constraints.maxWidth < 900;
            // Reserve clear vertical room above the top row so tiles stay well
            // below the top-right 56x56 Parent Gate at (top: 16, right: 16).
            final topPadding = isCompact ? 80.0 : 96.0;
            final bottomPadding = isCompact ? 18.0 : 48.0;
            final horizontalPadding = isCompact ? 32.0 : 88.0;
            final columnGap = isCompact ? 20.0 : 36.0;
            final rowGap = isCompact ? 16.0 : 36.0;

            final availableWidth = math.max(
              0.0,
              constraints.maxWidth - horizontalPadding * 2,
            );
            final availableHeight = math.max(
              0.0,
              constraints.maxHeight - topPadding - bottomPadding,
            );

            final rowCount = bottomRow.isEmpty ? 1 : 2;
            final maxCols = math.max(1, topRow.length);
            final maxWidthPerCard =
                (availableWidth - columnGap * (maxCols - 1)) / maxCols;
            final maxHeightPerCard =
                (availableHeight - rowGap * (rowCount - 1)) / rowCount;

            final cardHeight = math
                .min(
                  maxHeightPerCard,
                  maxWidthPerCard / _cardAspectRatio,
                )
                .clamp(48.0, 380.0);
            final cardWidth = cardHeight * _cardAspectRatio;

            return Padding(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                topPadding,
                horizontalPadding,
                bottomPadding,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildRow(
                      topRow,
                      cardWidth: cardWidth,
                      cardHeight: cardHeight,
                      columnGap: columnGap,
                    ),
                    if (bottomRow.isNotEmpty) ...[
                      SizedBox(height: rowGap),
                      _buildRow(
                        bottomRow,
                        cardWidth: cardWidth,
                        cardHeight: cardHeight,
                        columnGap: columnGap,
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildRow(
    List<WorldDefinition> rowWorlds, {
    required double cardWidth,
    required double cardHeight,
    required double columnGap,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < rowWorlds.length; i++) ...[
          if (i > 0) SizedBox(width: columnGap),
          SizedBox(
            width: cardWidth,
            height: cardHeight,
            child: _WorldPictureCard(
              world: rowWorlds[i],
              onTap: () => onSelectWorld(rowWorlds[i].id),
            ),
          ),
        ],
      ],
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          final radius = (constraints.maxHeight * 0.14).clamp(18.0, 36.0);
          final borderWidth = (constraints.maxHeight * 0.024).clamp(3.0, 6.0);
          final badgeSize = (constraints.maxHeight * 0.72).clamp(48.0, 240.0);

          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(radius),
              child: Ink(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(radius),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      world.skyColor,
                      world.groundColor,
                    ],
                    stops: const [0.68, 0.68],
                  ),
                  border: Border.all(color: Colors.white, width: borderWidth),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.14),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Center(
                  child: Container(
                    width: badgeSize,
                    height: badgeSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 14,
                          offset: const Offset(0, 5),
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
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
