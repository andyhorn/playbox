import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/ui/home_hub_view.dart';
import 'package:playbox/ui/paper_grain_overlay.dart';
import 'package:playbox/worlds/world_assets.dart';
import 'package:playbox/worlds/world_definition.dart';

class _Placement {
  const _Placement({
    required this.id,
    required this.label,
    required this.left,
    required this.bottom,
    required this.width,
    required this.pixelWidth,
    required this.pixelHeight,
  });

  final WorldId id;
  final String label;
  final double left;
  final double bottom;
  final double width;
  final int pixelWidth;
  final int pixelHeight;
}

const _placements = [
  _Placement(
    id: WorldId.airplaneSky,
    label: 'Airplane Sky',
    left: 32.1,
    bottom: 47.5,
    width: 20.1,
    pixelWidth: 640,
    pixelHeight: 325,
  ),
  _Placement(
    id: WorldId.shapeSorter,
    label: 'Shape Sorter',
    left: 55.0,
    bottom: 47.6,
    width: 15.4,
    pixelWidth: 519,
    pixelHeight: 479,
  ),
  _Placement(
    id: WorldId.moveAndGo,
    label: 'Move & Go',
    left: 78.2,
    bottom: 47.6,
    width: 9.7,
    pixelWidth: 320,
    pixelHeight: 560,
  ),
  _Placement(
    id: WorldId.fireStation,
    label: 'Fire Station',
    left: 21.2,
    bottom: 10.2,
    width: 25.3,
    pixelWidth: 640,
    pixelHeight: 450,
  ),
  _Placement(
    id: WorldId.digSite,
    label: 'Dig Site',
    left: 53.8,
    bottom: 10.4,
    width: 24.5,
    pixelWidth: 640,
    pixelHeight: 481,
  ),
];

Finder _artFinder(WorldId id) =>
    find.byKey(ValueKey('playroomToyArt-${id.name}'));

Finder _hitFinder(WorldId id) => find.byKey(ValueKey('playroomHit-${id.name}'));

Finder get _tintFinder => find.byKey(const ValueKey('playroomWindDownTint'));

double _renderedTintOpacity(WidgetTester tester) {
  final render = tester.renderObject<RenderAnimatedOpacity>(_tintFinder);
  return render.opacity.value;
}

Future<void> _pumpHub(
  WidgetTester tester, {
  required Size viewport,
  required ValueChanged<WorldId> onSelectWorld,
  bool reduceMotion = false,
  bool windDownActive = false,
}) async {
  await tester.binding.setSurfaceSize(viewport);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: HomeHubView(
        worlds: WorldRegistry.allWorlds,
        onSelectWorld: onSelectWorld,
        reduceMotion: reduceMotion,
        windDownActive: windDownActive,
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('paints paper grain over the playroom at 0.4 opacity', (
    tester,
  ) async {
    await _pumpHub(
      tester,
      viewport: const Size(1366, 1024),
      onSelectWorld: (_) {},
      reduceMotion: true,
    );

    final overlay = tester.widget<PaperGrainOverlay>(
      find.byType(PaperGrainOverlay),
    );
    expect(overlay.opacity, 0.4);
  });

  testWidgets('places toys on shelf and rug', (tester) async {
    await _pumpHub(
      tester,
      viewport: const Size(1366, 1024),
      onSelectWorld: (_) {},
      reduceMotion: true,
    );

    for (final placement in _placements) {
      final rect = tester.getRect(_artFinder(placement.id));
      final expectedWidth = 1366 * placement.width / 100;
      final expectedLeft = 1366 * placement.left / 100;
      final expectedBottom = 1024 - 1024 * placement.bottom / 100;
      expect(rect.left, closeTo(expectedLeft, 1), reason: placement.label);
      expect(rect.bottom, closeTo(expectedBottom, 1), reason: placement.label);
      expect(rect.width, closeTo(expectedWidth, 1), reason: placement.label);
      final expectedHeight =
          expectedWidth * placement.pixelHeight / placement.pixelWidth;
      expect(rect.height, closeTo(expectedHeight, 1), reason: placement.label);
    }
  });

  testWidgets('playroom hit targets', (tester) async {
    const viewports = [
      Size(667, 375),
      Size(1024, 768),
      Size(1180, 820),
      Size(1366, 1024),
    ];

    for (final viewport in viewports) {
      final selected = <WorldId>[];
      await _pumpHub(
        tester,
        viewport: viewport,
        onSelectWorld: selected.add,
        reduceMotion: true,
      );

      final scale = math.min(viewport.width / 1366, viewport.height / 1024);
      final minTarget = scale >= 0.7 ? 64.0 : 44.0;
      final gateOuter = viewport.height < 500 ? 56.0 : 100.0;
      final gateRect = Rect.fromLTWH(
        viewport.width - 16 - gateOuter,
        16,
        gateOuter,
        gateOuter,
      );
      final screen = Offset.zero & viewport;

      expect(find.byType(Text), findsNothing, reason: '$viewport');
      final hitRects = <WorldId, Rect>{};
      for (final placement in _placements) {
        expect(
          find.bySemanticsLabel(placement.label),
          findsOneWidget,
          reason: '$viewport ${placement.label}',
        );
        hitRects[placement.id] = tester.getRect(_hitFinder(placement.id));
      }

      for (final entry in hitRects.entries) {
        final rect = entry.value;
        final reason = '$viewport ${entry.key.name} $rect';
        expect(screen.contains(rect.topLeft), isTrue, reason: reason);
        expect(screen.contains(rect.bottomRight), isTrue, reason: reason);
        expect(rect.overlaps(gateRect), isFalse, reason: reason);
        expect(
          rect.shortestSide,
          greaterThanOrEqualTo(minTarget - 0.01),
          reason: reason,
        );
        for (final other in hitRects.entries) {
          if (other.key == entry.key) continue;
          expect(
            rect.overlaps(other.value),
            isFalse,
            reason: '$reason overlaps ${other.key.name}',
          );
        }
      }

      for (final placement in _placements) {
        final hit = hitRects[placement.id]!;
        final art = tester.getRect(_artFinder(placement.id));
        selected.clear();
        final marginX = (art.left - hit.left).clamp(0.0, double.infinity);
        final marginY = (art.top - hit.top).clamp(0.0, double.infinity);
        final inflatedPoint = marginX >= marginY
            ? Offset(hit.left + 2, hit.center.dy)
            : Offset(hit.center.dx, hit.top + 2);
        expect(art.contains(inflatedPoint), isFalse);
        await tester.tapAt(inflatedPoint);
        await tester.pump();
        expect(selected, [placement.id], reason: '$viewport inflated edge');
      }
    }
  });

  testWidgets('asset aspect ratios match placement table', (tester) async {
    for (final placement in _placements) {
      final path = WorldAssets.homeCardImageAsset(placement.id);
      final size = await tester.runAsync(() async {
        final data = await rootBundle.load(path);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        final frame = await codec.getNextFrame();
        final image = frame.image;
        final decoded = (image.width, image.height);
        image.dispose();
        codec.dispose();
        return decoded;
      });
      expect(size, (placement.pixelWidth, placement.pixelHeight), reason: path);
    }
  });

  testWidgets('reduce motion stops idle sway', (tester) async {
    await _pumpHub(
      tester,
      viewport: const Size(1366, 1024),
      onSelectWorld: (_) {},
      reduceMotion: true,
    );

    await tester.pumpAndSettle();

    for (final placement in _placements) {
      final art = tester.widget<Transform>(_artFinder(placement.id));
      expect(art.transform, equals(Matrix4.identity()));
    }
  });

  testWidgets('idle sway tilts toys while motion is allowed', (tester) async {
    await _pumpHub(
      tester,
      viewport: const Size(1366, 1024),
      onSelectWorld: (_) {},
    );

    await tester.pump(const Duration(milliseconds: 500));

    final art = tester.widget<Transform>(_artFinder(WorldId.airplaneSky));
    expect(art.transform, isNot(equals(Matrix4.identity())));
  });

  testWidgets('wind-down stills and dims playroom', (tester) async {
    final selected = <WorldId>[];
    await _pumpHub(
      tester,
      viewport: const Size(1366, 1024),
      onSelectWorld: selected.add,
      windDownActive: true,
    );

    await tester.pumpAndSettle();

    expect(_renderedTintOpacity(tester), 1);
    for (final placement in _placements) {
      final art = tester.widget<Transform>(_artFinder(placement.id));
      expect(art.transform, equals(Matrix4.identity()));
    }

    await tester.tap(find.bySemanticsLabel('Dig Site'));
    await tester.pump();
    expect(selected, [WorldId.digSite]);
  });

  testWidgets('wind-down tint is invisible when not active', (tester) async {
    await _pumpHub(
      tester,
      viewport: const Size(1366, 1024),
      onSelectWorld: (_) {},
      reduceMotion: true,
    );
    await tester.pumpAndSettle();

    expect(_renderedTintOpacity(tester), 0);
  });

  testWidgets('toggling wind-down at runtime stills then resumes sway', (
    tester,
  ) async {
    Future<void> pumpWith({required bool windDownActive}) {
      return tester.pumpWidget(
        MaterialApp(
          home: HomeHubView(
            worlds: WorldRegistry.allWorlds,
            onSelectWorld: (_) {},
            windDownActive: windDownActive,
          ),
        ),
      );
    }

    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await pumpWith(windDownActive: false);
    await tester.pump(const Duration(milliseconds: 500));
    for (final placement in _placements) {
      final art = tester.widget<Transform>(_artFinder(placement.id));
      expect(art.transform, isNot(equals(Matrix4.identity())));
    }
    expect(_renderedTintOpacity(tester), 0);

    await pumpWith(windDownActive: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final midway = _renderedTintOpacity(tester);
    expect(midway, greaterThan(0));
    expect(midway, lessThan(1));
    for (final placement in _placements) {
      final art = tester.widget<Transform>(_artFinder(placement.id));
      expect(art.transform, equals(Matrix4.identity()));
    }

    await tester.pump(const Duration(milliseconds: 600));
    expect(_renderedTintOpacity(tester), 1);

    await pumpWith(windDownActive: false);
    await tester.pump(const Duration(milliseconds: 500));
    final airplane = tester.widget<Transform>(_artFinder(WorldId.airplaneSky));
    expect(airplane.transform, isNot(equals(Matrix4.identity())));
  });

  testWidgets('press-lift drops on cancel', (tester) async {
    final selected = <WorldId>[];
    await _pumpHub(
      tester,
      viewport: const Size(1366, 1024),
      onSelectWorld: selected.add,
      reduceMotion: true,
    );

    final hit = tester.getRect(_hitFinder(WorldId.digSite));
    final gesture = await tester.startGesture(hit.center);
    await tester.pump();
    final lifted = tester.widget<Transform>(_artFinder(WorldId.digSite));
    expect(lifted.transform, isNot(equals(Matrix4.identity())));

    await gesture.moveBy(Offset(0, hit.height));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    final dropped = tester.widget<Transform>(_artFinder(WorldId.digSite));
    expect(dropped.transform, equals(Matrix4.identity()));
    expect(selected, isEmpty);
  });
}
