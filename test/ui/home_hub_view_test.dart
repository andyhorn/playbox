import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/activities/activity_definition.dart';
import 'package:playbox/ui/home_hub_view.dart';
import 'package:playbox/ui/paper_grain_overlay.dart';
import 'package:playbox/ui/storybook_palette.dart';
import 'package:playbox/worlds/world_definition.dart';

const List<String> _topRowWorldLabels = [
  'Fire Station',
  'Dig Site',
  'Airplane Sky',
  'Shape Sorter',
  'Move & Go',
];

const List<String> _bottomRowActivityLabels = [
  'Coloring',
  'Letter Find',
  'Number Find',
  'Count Play',
];

const List<String> _allCardLabels = [
  ..._topRowWorldLabels,
  ..._bottomRowActivityLabels,
];

Finder _cardArtFinder(String keySuffix) =>
    find.byKey(ValueKey('homeCardArt-$keySuffix'));

Finder _cardHitFinder(String keySuffix) =>
    find.byKey(ValueKey('homeCardHit-$keySuffix'));

Finder get _tintFinder => find.byKey(const ValueKey('playroomWindDownTint'));

double _renderedTintOpacity(WidgetTester tester) {
  final render = tester.renderObject<RenderAnimatedOpacity>(_tintFinder);
  return render.opacity.value;
}

Future<void> _pumpHub(
  WidgetTester tester, {
  required Size viewport,
  ValueChanged<WorldId>? onSelectWorld,
  ValueChanged<ActivityId>? onSelectActivity,
  bool reduceMotion = false,
  bool windDownActive = false,
}) async {
  await tester.binding.setSurfaceSize(viewport);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: HomeHubView(
        worlds: WorldRegistry.allWorlds,
        activities: ActivityRegistry.allActivities,
        onSelectWorld: onSelectWorld ?? (_) {},
        onSelectActivity: onSelectActivity ?? (_) {},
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
      reduceMotion: true,
    );

    final overlay = tester.widget<PaperGrainOverlay>(
      find.byType(PaperGrainOverlay),
    );
    expect(overlay.opacity, 0.4);
  });

  testWidgets(
    'lays out all 9 uniform cards in a start-aligned wrapping grid with zero scrolling and zero Text widgets',
    (tester) async {
      await _pumpHub(
        tester,
        viewport: const Size(1366, 1024),
        reduceMotion: true,
      );

      expect(find.byType(Text), findsNothing);
      expect(find.byType(Scrollable), findsNothing);

      final allRects = [
        for (final label in _allCardLabels)
          tester.getRect(find.bySemanticsLabel(label)),
      ];
      final row1 = allRects.sublist(0, 4);
      final row2 = allRects.sublist(4, 8);
      final row3 = allRects.sublist(8);

      // All rows share a horizontal band, sit left-to-right, and are start-aligned.
      for (var i = 0; i < 4; i++) {
        expect(row1[i].top, closeTo(row1.first.top, 1));
        expect(row2[i].top, closeTo(row2.first.top, 1));
        expect(row2[i].top, greaterThan(row1.first.bottom));
        expect(row2[i].left, closeTo(row1[i].left, 1));
        if (i > 0) {
          expect(row1[i].left, greaterThan(row1[i - 1].right));
          expect(row2[i].left, greaterThan(row2[i - 1].right));
        }
      }
      expect(row3.single.top, greaterThan(row2.first.bottom));
      expect(row3.single.left, closeTo(row1.first.left, 1));

      // Every card shares identical dimensions and paperCream background color.
      for (final rect in allRects) {
        expect(rect.width, closeTo(allRects.first.width, 0.5));
        expect(rect.height, closeTo(allRects.first.height, 0.5));
      }
      for (final world in WorldRegistry.allWorlds) {
        final box = tester.widget<DecoratedBox>(
          find.descendant(
            of: _cardArtFinder(world.id.name),
            matching: find.byType(DecoratedBox),
          ),
        );
        expect(
          (box.decoration as BoxDecoration).color,
          StorybookPalette.paperCream,
        );
      }

      // Letter Find and Number Find render mini Choice Tiles via CustomPaint.
      expect(
        find.byKey(const ValueKey('miniChoiceTiles-letterFind')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('miniChoiceTiles-numberFind')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'keeps all 8 hit targets non-overlapping, clear of Parent Gate, and meeting minimum sizes across landscape viewports',
    (tester) async {
      const viewports = [
        Size(667, 375),
        Size(1024, 768),
        Size(1180, 820),
        Size(1366, 1024),
      ];

      for (final viewport in viewports) {
        final selectedWorlds = <WorldId>[];
        final selectedActivities = <ActivityId>[];
        await _pumpHub(
          tester,
          viewport: viewport,
          onSelectWorld: selectedWorlds.add,
          onSelectActivity: selectedActivities.add,
          reduceMotion: true,
        );

        final scale = math.min(viewport.width / 1366, viewport.height / 1024);
        final minTarget = scale >= 0.7 ? 96.0 : 44.0;
        final gateOuter = viewport.height < 500 ? 56.0 : 100.0;
        final gateRect = Rect.fromLTWH(
          viewport.width - 16 - gateOuter,
          16,
          gateOuter,
          gateOuter,
        );
        final screen = Offset.zero & viewport;

        expect(find.byType(Text), findsNothing, reason: '$viewport');
        final hitRects = <String, Rect>{};
        for (final label in _allCardLabels) {
          final finder = find.bySemanticsLabel(label);
          expect(finder, findsOneWidget, reason: '$viewport $label');
          hitRects[label] = tester.getRect(finder);
        }

        for (final entry in hitRects.entries) {
          final rect = entry.value;
          final reason = '$viewport ${entry.key} $rect';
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
              reason: '$reason overlaps ${other.key}',
            );
          }
        }

        // Verify tapping all 5 Worlds and 3 Activities fires the right callback.
        for (final world in WorldRegistry.allWorlds) {
          selectedWorlds.clear();
          await tester.tap(find.bySemanticsLabel(world.accessibilityLabel));
          await tester.pump();
          expect(selectedWorlds, [world.id], reason: '$viewport ${world.id}');
        }
        for (final activity in ActivityRegistry.allActivities) {
          selectedActivities.clear();
          await tester.tap(find.bySemanticsLabel(activity.accessibilityLabel));
          await tester.pump();
          expect(
            selectedActivities,
            [activity.id],
            reason: '$viewport ${activity.id}',
          );
        }
      }
    },
  );

  testWidgets('reduce motion stops idle sway', (tester) async {
    await _pumpHub(
      tester,
      viewport: const Size(1366, 1024),
      reduceMotion: true,
    );

    await tester.pumpAndSettle();

    for (final world in WorldRegistry.allWorlds) {
      final art = tester.widget<Transform>(_cardArtFinder(world.id.name));
      expect(art.transform, equals(Matrix4.identity()));
    }
    for (final activity in ActivityRegistry.allActivities) {
      final art = tester.widget<Transform>(_cardArtFinder(activity.id.name));
      expect(art.transform, equals(Matrix4.identity()));
    }
  });

  testWidgets('idle sway gently animates cards while motion is allowed', (
    tester,
  ) async {
    await _pumpHub(
      tester,
      viewport: const Size(1366, 1024),
    );

    await tester.pump(const Duration(milliseconds: 500));

    final art = tester.widget<Transform>(
      _cardArtFinder(WorldId.airplaneSky.name),
    );
    expect(art.transform, isNot(equals(Matrix4.identity())));
  });

  testWidgets(
    'wind-down dims Home Hub into starry twilight, stills sway, and keeps all 8 cards tappable',
    (tester) async {
      final selectedWorlds = <WorldId>[];
      final selectedActivities = <ActivityId>[];
      await _pumpHub(
        tester,
        viewport: const Size(1366, 1024),
        onSelectWorld: selectedWorlds.add,
        onSelectActivity: selectedActivities.add,
        windDownActive: true,
      );

      await tester.pumpAndSettle();

      expect(_renderedTintOpacity(tester), 1);
      expect(
        find.byKey(const ValueKey('homeHubTwilightStars')),
        findsOneWidget,
      );
      for (final world in WorldRegistry.allWorlds) {
        final art = tester.widget<Transform>(_cardArtFinder(world.id.name));
        expect(art.transform, equals(Matrix4.identity()));
      }
      for (final activity in ActivityRegistry.allActivities) {
        final art = tester.widget<Transform>(_cardArtFinder(activity.id.name));
        expect(art.transform, equals(Matrix4.identity()));
      }

      await tester.tap(find.bySemanticsLabel('Dig Site'));
      await tester.pump();
      expect(selectedWorlds, [WorldId.digSite]);

      await tester.tap(find.bySemanticsLabel('Letter Find'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Number Find'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Count Play'));
      await tester.pump();
      expect(selectedActivities, [
        ActivityId.letterFind,
        ActivityId.numberFind,
        ActivityId.countPlay,
      ]);
    },
  );

  testWidgets('wind-down tint is invisible when not active', (tester) async {
    await _pumpHub(
      tester,
      viewport: const Size(1366, 1024),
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
            activities: ActivityRegistry.allActivities,
            onSelectWorld: (_) {},
            onSelectActivity: (_) {},
            windDownActive: windDownActive,
          ),
        ),
      );
    }

    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await pumpWith(windDownActive: false);
    await tester.pump(const Duration(milliseconds: 500));
    final movingArt = tester.widget<Transform>(
      _cardArtFinder(WorldId.airplaneSky.name),
    );
    expect(movingArt.transform, isNot(equals(Matrix4.identity())));
    expect(_renderedTintOpacity(tester), 0);

    await pumpWith(windDownActive: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final midway = _renderedTintOpacity(tester);
    expect(midway, greaterThan(0));
    expect(midway, lessThan(1));
    final stilledArt = tester.widget<Transform>(
      _cardArtFinder(WorldId.airplaneSky.name),
    );
    expect(stilledArt.transform, equals(Matrix4.identity()));

    await tester.pump(const Duration(milliseconds: 600));
    expect(_renderedTintOpacity(tester), 1);

    await pumpWith(windDownActive: false);
    await tester.pump(const Duration(milliseconds: 500));
    final resumedArt = tester.widget<Transform>(
      _cardArtFinder(WorldId.airplaneSky.name),
    );
    expect(resumedArt.transform, isNot(equals(Matrix4.identity())));
  });

  testWidgets('press-lift drops on cancel', (tester) async {
    final selected = <WorldId>[];
    await _pumpHub(
      tester,
      viewport: const Size(1366, 1024),
      onSelectWorld: selected.add,
      reduceMotion: true,
    );

    final hit = tester.getRect(_cardHitFinder(WorldId.digSite.name));
    final gesture = await tester.startGesture(hit.center);
    await tester.pump();
    final lifted = tester.widget<Transform>(_cardArtFinder(WorldId.digSite.name));
    expect(lifted.transform, isNot(equals(Matrix4.identity())));

    await gesture.moveBy(Offset(0, hit.height));
    await tester.pump();
    await gesture.up();
    await tester.pump();

    final dropped = tester.widget<Transform>(
      _cardArtFinder(WorldId.digSite.name),
    );
    expect(dropped.transform, equals(Matrix4.identity()));
    expect(selected, isEmpty);
  });

  testWidgets(
    'wraps Shape Sorter to the next start-aligned slot at matching size when rough-draft activities are hidden',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1366, 1024));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: HomeHubView(
            worlds: [
              for (final world in WorldRegistry.allWorlds)
                if (world.id != WorldId.moveAndGo) world,
            ],
            activities: [ActivityRegistry.byId(ActivityId.coloring)],
            onSelectWorld: (_) {},
            onSelectActivity: (_) {},
            reduceMotion: true,
          ),
        ),
      );
      await tester.pump();

      final fireStationRect = tester.getRect(
        find.bySemanticsLabel('Fire Station'),
      );
      final digSiteRect = tester.getRect(
        find.bySemanticsLabel('Dig Site'),
      );
      final shapeSorterRect = tester.getRect(
        find.bySemanticsLabel('Shape Sorter'),
      );
      final coloringRect = tester.getRect(
        find.bySemanticsLabel('Coloring'),
      );
      expect(shapeSorterRect.width, closeTo(fireStationRect.width, 0.5));
      expect(shapeSorterRect.height, closeTo(fireStationRect.height, 0.5));
      expect(shapeSorterRect.left, closeTo(fireStationRect.left, 0.5));
      expect(shapeSorterRect.top, greaterThan(fireStationRect.bottom));
      expect(coloringRect.width, closeTo(fireStationRect.width, 0.5));
      expect(coloringRect.height, closeTo(fireStationRect.height, 0.5));
      expect(coloringRect.left, closeTo(digSiteRect.left, 0.5));
      expect(coloringRect.top, closeTo(shapeSorterRect.top, 0.5));
    },
  );

  testWidgets('covers wide viewports with the playroom backdrop without letterbox bars', (
    tester,
  ) async {
    const viewport = Size(1210, 834);
    await _pumpHub(tester, viewport: viewport, reduceMotion: true);

    final backdrop = find.byWidgetPredicate((widget) {
      if (widget is! DecoratedBox) return false;
      final decoration = widget.decoration;
      return decoration is BoxDecoration &&
          decoration.image?.fit == BoxFit.cover;
    });
    expect(backdrop, findsOneWidget);
    expect(tester.getRect(backdrop), Offset.zero & viewport);
  });
}
