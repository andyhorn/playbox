import 'dart:ui' show Tristate;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/coloring/coloring_pages.dart';
import 'package:playbox/flame/coloring_game.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/coloring_stage.dart';
import 'package:playbox/ui/playbox_app.dart';

import '../helpers/fake_audio_port.dart';
import '../helpers/fake_clock.dart';
import '../helpers/storybook_fade.dart';

Future<void> _holdAndAdvance(
  WidgetTester tester,
  FakeClock clock,
  Finder target,
  Duration duration,
) async {
  final gesture = await tester.startGesture(tester.getCenter(target));
  await tester.pump();
  clock.advance(duration);
  await tester.pump(const Duration(milliseconds: 16));
  await gesture.up();
  await tester.pump();
}

Future<ColoringGame> _enterColoring(
  WidgetTester tester, {
  required FakeAudioPort audio,
  required FakeClock clock,
  required InMemorySettingsStore store,
  Size surfaceSize = const Size(1366, 1024),
}) async {
  tester.view.physicalSize = surfaceSize;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    PlayboxApp(audio: audio, clock: clock, settings: store),
  );
  await tester.pump();
  await tester.tap(find.bySemanticsLabel('Coloring'));
  await tester.pump();
  await tester.pump();
  await pumpStorybookFade(tester);
  await tester.pump(const Duration(milliseconds: 50));

  final game = tester
      .widget<GameWidget<ColoringGame>>(find.byType(GameWidget<ColoringGame>))
      .game!;
  expect(find.byType(ColoringStage), findsOneWidget);
  return game;
}

bool _undoIsEnabled(WidgetTester tester, Finder undoFinder) =>
    tester
        .getSemantics(undoFinder)
        .getSemanticsData()
        .flagsCollection
        .isEnabled ==
    Tristate.isTrue;

/// Size of the circular face (the inner [SizedBox]) of a tray button,
/// found as the nearest [SizedBox] ancestor of [inner]. The Semantics
/// outer box is larger by the border width on each side, because the
/// container pads for its border.
Size _trayButtonFaceSize(WidgetTester tester, Finder inner) => tester.getSize(
  find.ancestor(of: inner, matching: find.byType(SizedBox)).first,
);

void main() {
  testWidgets(
    'collapsed bottom tray shows only Undo, Tool and Colour menu buttons, displaying the current selection, with no tray items',
    (tester) async {
      final audio = FakeAudioPort();
      final clock = FakeClock(DateTime(2026, 12, 22, 10, 0));
      final store = InMemorySettingsStore();
      final game = await _enterColoring(
        tester,
        audio: audio,
        clock: clock,
        store: store,
      );
      final controller = game.controller;

      expect(find.byType(ColoringBottomTray), findsOneWidget);
      expect(find.bySemanticsLabel('Undo'), findsOneWidget);
      expect(find.bySemanticsLabel('Tool: Crayon'), findsOneWidget);
      expect(find.bySemanticsLabel('Colour: Red'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('tool-icon-crayon')),
        findsOneWidget,
      );

      // Hidden trays: no Tool or Colour items are visible while collapsed.
      for (final label in ['Pencil', 'Marker', 'Bucket', 'Eraser']) {
        expect(find.bySemanticsLabel(label), findsNothing, reason: label);
      }
      for (final label in ['Red', 'Orange', 'Blue', 'Brown']) {
        expect(find.bySemanticsLabel(label), findsNothing, reason: label);
      }
      // Icon-only: no visible text anywhere on the stage.
      expect(find.byType(Text), findsNothing);
      expect(controller.selectedTool, equals(ColoringTool.crayon));
      expect(controller.selectedColour.id, equals('red'));
    },
  );

  testWidgets(
    'Undo sits left of the Tool menu, which sits left of the Colour menu',
    (tester) async {
      final audio = FakeAudioPort();
      final clock = FakeClock(DateTime(2026, 12, 22, 10, 0));
      final store = InMemorySettingsStore();
      await _enterColoring(tester, audio: audio, clock: clock, store: store);

      final undoX = tester.getCenter(find.bySemanticsLabel('Undo')).dx;
      final toolX = tester.getCenter(find.bySemanticsLabel('Tool: Crayon')).dx;
      final colourX = tester.getCenter(find.bySemanticsLabel('Colour: Red')).dx;
      expect(undoX, lessThan(toolX));
      expect(toolX, lessThan(colourX));
    },
  );

  testWidgets('two-tap Clear Page clears Fills and empties undo history', (
    tester,
  ) async {
    final audio = FakeAudioPort();
    final clock = FakeClock(DateTime(2026, 12, 22, 10, 0));
    final store = InMemorySettingsStore();
    final game = await _enterColoring(
      tester,
      audio: audio,
      clock: clock,
      store: store,
    );
    final controller = game.controller;

    final stroke = await tester.startGesture(const Offset(683, 360));
    await tester.pump();
    await stroke.up();
    await tester.pump();
    expect(controller.currentPageStrokes, hasLength(1));

    await tester.tap(find.bySemanticsLabel('Tool: Crayon'));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Bucket'));
    await tester.pump();
    await tester.tapAt(const Offset(683, 360));
    await tester.pump();
    expect(controller.currentPageFills, hasLength(1));
    expect(controller.canUndo, isTrue);

    await tester.tap(find.bySemanticsLabel('Clear Page'));
    await tester.pump();
    expect(controller.currentPageFills, hasLength(1));
    await tester.tap(find.bySemanticsLabel('Clear Page'));
    await tester.pump();
    expect(controller.currentPageFills, isEmpty);
    expect(controller.currentPageStrokes, isEmpty);
    expect(controller.canUndo, isFalse);
    expect(_undoIsEnabled(tester, find.bySemanticsLabel('Undo')), isFalse);
  });

  testWidgets(
    'tapping the Tool menu expands only the Tool tray; picking applies through the controller and collapses it',
    (tester) async {
      final audio = FakeAudioPort();
      final clock = FakeClock(DateTime(2026, 12, 22, 10, 0));
      final store = InMemorySettingsStore();
      final game = await _enterColoring(
        tester,
        audio: audio,
        clock: clock,
        store: store,
      );
      final controller = game.controller;

      await tester.tap(find.bySemanticsLabel('Tool: Crayon'));
      await tester.pump();

      expect(find.bySemanticsLabel('Pencil'), findsOneWidget);
      expect(find.bySemanticsLabel('Marker'), findsOneWidget);
      expect(find.bySemanticsLabel('Bucket'), findsOneWidget);
      expect(find.bySemanticsLabel('Eraser'), findsOneWidget);
      expect(find.bySemanticsLabel('Crayon'), findsOneWidget);
      // Only the Tool tray: no Colour items.
      expect(find.bySemanticsLabel('Blue'), findsNothing);
      expect(find.bySemanticsLabel('Red'), findsNothing);
      expect(controller.selectedTool, equals(ColoringTool.crayon));

      await tester.tap(find.bySemanticsLabel('Pencil'));
      await tester.pump();

      expect(controller.selectedTool, equals(ColoringTool.pencil));
      expect(controller.selectedColour.id, equals('red'));
      expect(find.bySemanticsLabel('Tool: Pencil'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('tool-icon-pencil')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Pencil'), findsNothing);
      expect(find.bySemanticsLabel('Marker'), findsNothing);
    },
  );

  testWidgets(
    'open Tool tray shows a painted icon for every Tool',
    (tester) async {
      final audio = FakeAudioPort();
      final clock = FakeClock(DateTime(2026, 12, 22, 10, 0));
      final store = InMemorySettingsStore();
      await _enterColoring(tester, audio: audio, clock: clock, store: store);

      await tester.tap(find.bySemanticsLabel('Tool: Crayon'));
      await tester.pump();

      // The menu button shows the current Tool too, so the selected
      // Crayon appears twice (menu + tray); the others once each.
      expect(
        find.byKey(const ValueKey('tool-icon-crayon')),
        findsNWidgets(2),
      );
      for (final name in ['pencil', 'marker', 'bucket', 'eraser']) {
        expect(
          find.byKey(ValueKey('tool-icon-$name')),
          findsOneWidget,
          reason: name,
        );
      }
    },
  );

  testWidgets(
    'tapping the Colour menu expands only the Colour tray; picking applies and collapses, and tapping the other menu switches trays',
    (tester) async {
      final audio = FakeAudioPort();
      final clock = FakeClock(DateTime(2026, 12, 22, 10, 0));
      final store = InMemorySettingsStore();
      final game = await _enterColoring(
        tester,
        audio: audio,
        clock: clock,
        store: store,
      );
      final controller = game.controller;

      await tester.tap(find.bySemanticsLabel('Tool: Crayon'));
      await tester.pump();
      expect(find.bySemanticsLabel('Pencil'), findsOneWidget);

      // Tapping the other menu button closes the Tool tray and opens Colour.
      await tester.tap(find.bySemanticsLabel('Colour: Red'));
      await tester.pump();

      expect(find.bySemanticsLabel('Pencil'), findsNothing);
      expect(find.bySemanticsLabel('Blue'), findsOneWidget);
      expect(find.bySemanticsLabel('Brown'), findsOneWidget);
      expect(controller.selectedTool, equals(ColoringTool.crayon));
      expect(controller.selectedColour.id, equals('red'));

      await tester.tap(find.bySemanticsLabel('Blue'));
      await tester.pump();

      expect(controller.selectedColour.id, equals('blue'));
      expect(controller.selectedTool, equals(ColoringTool.crayon));
      expect(find.bySemanticsLabel('Colour: Blue'), findsOneWidget);
      expect(find.bySemanticsLabel('Blue'), findsNothing);
    },
  );

  testWidgets(
    'tapping the paper collapses an open tray without changing Tool or Colour',
    (tester) async {
      final audio = FakeAudioPort();
      final clock = FakeClock(DateTime(2026, 12, 22, 10, 0));
      final store = InMemorySettingsStore();
      final game = await _enterColoring(
        tester,
        audio: audio,
        clock: clock,
        store: store,
      );
      final controller = game.controller;

      await tester.tap(find.bySemanticsLabel('Tool: Crayon'));
      await tester.pump();
      expect(find.bySemanticsLabel('Pencil'), findsOneWidget);

      await tester.tapAt(const Offset(683, 360));
      await tester.pump();

      expect(find.bySemanticsLabel('Pencil'), findsNothing);
      expect(controller.selectedTool, equals(ColoringTool.crayon));
      expect(controller.selectedColour.id, equals('red'));

      // Same for the Colour tray.
      await tester.tap(find.bySemanticsLabel('Colour: Red'));
      await tester.pump();
      expect(find.bySemanticsLabel('Blue'), findsOneWidget);

      await tester.tapAt(const Offset(683, 360));
      await tester.pump();

      expect(find.bySemanticsLabel('Blue'), findsNothing);
      expect(controller.selectedTool, equals(ColoringTool.crayon));
      expect(controller.selectedColour.id, equals('red'));
    },
  );

  testWidgets(
    'Undo is dimmed when empty, enabled after a stroke and after a Fill, and undoes both',
    (tester) async {
      final audio = FakeAudioPort();
      final clock = FakeClock(DateTime(2026, 12, 22, 10, 0));
      final store = InMemorySettingsStore();
      final game = await _enterColoring(
        tester,
        audio: audio,
        clock: clock,
        store: store,
      );
      final controller = game.controller;
      final undoFinder = find.bySemanticsLabel('Undo');

      expect(undoFinder, findsOneWidget);
      expect(controller.canUndo, isFalse);
      expect(_undoIsEnabled(tester, undoFinder), isFalse);

      // Stroke enables Undo.
      final stroke = await tester.startGesture(const Offset(683, 360));
      await tester.pump();
      await stroke.moveTo(const Offset(720, 390));
      await tester.pump();
      await stroke.up();
      await tester.pump();
      expect(controller.currentPageStrokes, hasLength(1));
      expect(controller.canUndo, isTrue);
      expect(_undoIsEnabled(tester, undoFinder), isTrue);

      await tester.tap(undoFinder);
      await tester.pump();
      expect(controller.currentPageStrokes, isEmpty);
      expect(_undoIsEnabled(tester, undoFinder), isFalse);

      // A Bucket Fill also enables Undo.
      await tester.tap(find.bySemanticsLabel('Tool: Crayon'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Bucket'));
      await tester.pump();
      expect(controller.selectedTool, equals(ColoringTool.bucket));

      await tester.tapAt(const Offset(683, 360));
      await tester.pump();
      expect(controller.currentPageFills, hasLength(1));
      expect(controller.canUndo, isTrue);
      expect(_undoIsEnabled(tester, undoFinder), isTrue);

      await tester.tap(undoFinder);
      await tester.pump();
      expect(controller.currentPageFills, isEmpty);
      expect(_undoIsEnabled(tester, undoFinder), isFalse);
    },
  );

  testWidgets(
    'Wind-Down sleep hides the menu buttons and trays but keeps Undo visible and usable',
    (tester) async {
      final audio = FakeAudioPort();
      final clock = FakeClock(DateTime(2026, 12, 22, 10, 0));
      final store = InMemorySettingsStore();
      final game = await _enterColoring(
        tester,
        audio: audio,
        clock: clock,
        store: store,
      );
      final controller = game.controller;

      final stroke = await tester.startGesture(const Offset(683, 360));
      await tester.pump();
      await stroke.up();
      await tester.pump();
      expect(controller.currentPageStrokes, hasLength(1));

      await tester.tap(find.bySemanticsLabel('Tool: Crayon'));
      await tester.pump();
      expect(find.bySemanticsLabel('Pencil'), findsOneWidget);

      await _holdAndAdvance(
        tester,
        clock,
        find.bySemanticsLabel('Parent Gate'),
        const Duration(seconds: 4),
      );
      await tester.tap(find.text('Sleep Now'));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Parent Corner'));
      await tester.pump();

      expect(controller.isSleeping, isTrue);
      expect(find.bySemanticsLabel('Tool: Crayon'), findsNothing);
      expect(find.bySemanticsLabel('Colour: Red'), findsNothing);
      expect(find.bySemanticsLabel('Pencil'), findsNothing);
      expect(find.bySemanticsLabel('Next Page'), findsNothing);

      // The #105 deviation is preserved: Undo stays visible, enabled, usable.
      final undoFinder = find.bySemanticsLabel('Undo');
      expect(undoFinder, findsOneWidget);
      expect(_undoIsEnabled(tester, undoFinder), isTrue);
      await tester.tap(undoFinder);
      await tester.pump();
      expect(controller.currentPageStrokes, isEmpty);
    },
  );

  testWidgets(
    'non-compact viewport (height >= 500) uses 76px tray buttons with 46px icons',
    (tester) async {
      final audio = FakeAudioPort();
      final clock = FakeClock(DateTime(2026, 12, 22, 10, 0));
      final store = InMemorySettingsStore();
      await _enterColoring(
        tester,
        audio: audio,
        clock: clock,
        store: store,
        surfaceSize: const Size(1366, 1024),
      );

      expect(
        _trayButtonFaceSize(tester, find.byIcon(Icons.undo_rounded)),
        const Size(76, 76),
      );

      await tester.tap(find.bySemanticsLabel('Tool: Crayon'));
      await tester.pump();

      expect(
        _trayButtonFaceSize(
          tester,
          find.byKey(const ValueKey('tool-icon-pencil')),
        ),
        const Size(76, 76),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('tool-icon-pencil'))),
        const Size(46, 46),
      );
    },
  );

  testWidgets(
    'compact viewport (height < 500) uses 52px tray buttons with 32px icons',
    (tester) async {
      final audio = FakeAudioPort();
      final clock = FakeClock(DateTime(2026, 12, 22, 10, 0));
      final store = InMemorySettingsStore();
      await _enterColoring(
        tester,
        audio: audio,
        clock: clock,
        store: store,
        surfaceSize: const Size(1366, 400),
      );

      expect(
        _trayButtonFaceSize(tester, find.byIcon(Icons.undo_rounded)),
        const Size(52, 52),
      );

      await tester.tap(find.bySemanticsLabel('Tool: Crayon'));
      await tester.pump();

      expect(
        _trayButtonFaceSize(
          tester,
          find.byKey(const ValueKey('tool-icon-pencil')),
        ),
        const Size(52, 52),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('tool-icon-pencil'))),
        const Size(32, 32),
      );
    },
  );
}
