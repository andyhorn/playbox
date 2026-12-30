import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/coloring/coloring_pages.dart';
import 'package:playbox/controllers/coloring_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/settings_store.dart';

import '../helpers/fake_audio_port.dart';
import '../helpers/fake_clock.dart';

/// Mini page with a background Region and two small subject circles, used
/// to exercise subject/background and completion behaviour in isolation.
ColoringPageDefinition _miniTwoRegionPage() => ColoringPageDefinition(
  id: ColoringPageId.sun,
  accessibilityLabel: 'Mini Test Page',
  regions: [
    ColoringRegion(
      id: 'bg',
      path: Path()..addRect(ColoringPageCatalog.artRect),
      isBackground: true,
    ),
    ColoringRegion(
      id: 'leftCircle',
      path: Path()
        ..addOval(Rect.fromCircle(center: const Offset(450, 400), radius: 50)),
    ),
    ColoringRegion(
      id: 'rightCircle',
      path: Path()
        ..addOval(Rect.fromCircle(center: const Offset(750, 400), radius: 50)),
    ),
  ],
);

/// Draws one completed stroke: pointer down at [start], moves through
/// [moves], then pointer up.
void _drawStroke(
  ColoringController controller,
  int pointerId,
  Offset start, [
  List<Offset> moves = const [],
]) {
  controller.handlePointerDown(pointerId, start);
  for (final move in moves) {
    controller.handlePointerMove(pointerId, move);
  }
  controller.handlePointerUp(pointerId);
}

void main() {
  late FakeClock clock;
  late FakeAudioPort audio;
  late ParentSettingsController parentSettings;
  late ColoringController controller;

  setUp(() {
    clock = FakeClock(DateTime(2026, 12, 22, 10, 0));
    audio = FakeAudioPort();
    parentSettings = ParentSettingsController(
      settings: InMemorySettingsStore(),
      clock: clock,
    );
    controller = ColoringController(
      audio: audio,
      clock: clock,
      parentSettings: parentSettings,
    );
  });

  tearDown(() {
    controller.dispose();
    parentSettings.dispose();
  });

  test('starts on the first coloring page with 8 starter pages, Crayon and Red selected', () {
    expect(controller.pages, hasLength(8));
    expect(controller.currentPageIndex, equals(0));
    expect(controller.currentPage.id, equals(ColoringPageId.sun));
    expect(controller.selectedTool, equals(ColoringTool.crayon));
    expect(controller.selectedColourIndex, equals(0));
    expect(controller.selectedColour.id, equals('red'));
    expect(controller.hasAnyStrokesOnCurrentPage, isFalse);
  });

  test('colour set has exactly eight colours and no eraser colour', () {
    expect(controller.colours, hasLength(8));
    expect(
      controller.colours.map((c) => c.id),
      equals([
        'red',
        'orange',
        'yellow',
        'green',
        'blue',
        'purple',
        'pink',
        'brown',
      ]),
    );
    expect(
      controller.colours.map((c) => c.accessibilityLabel),
      isNot(contains('Eraser')),
    );
  });

  test('tools are Crayon, Pencil, Marker, Bucket and Eraser', () {
    expect(
      ColoringTool.values,
      equals([
        ColoringTool.crayon,
        ColoringTool.pencil,
        ColoringTool.marker,
        ColoringTool.bucket,
        ColoringTool.eraser,
      ]),
    );
    expect(ColoringTool.eraser.isEraser, isTrue);
    expect(ColoringTool.bucket.isBucket, isTrue);
    expect(ColoringTool.crayon.isEraser, isFalse);
    expect(ColoringTool.pencil.isEraser, isFalse);
    expect(ColoringTool.marker.isEraser, isFalse);
    expect(ColoringTool.crayon.isBucket, isFalse);
    expect(ColoringTool.pencil.isBucket, isFalse);
    expect(ColoringTool.marker.isBucket, isFalse);
    expect(ColoringTool.eraser.isBucket, isFalse);
  });

  test(
    'tool widths are locked: Crayon 58, Pencil 20, Marker 36, Eraser 68',
    () {
    expect(ColoringTool.crayon.strokeWidth, equals(58.0));
    expect(ColoringTool.pencil.strokeWidth, equals(20.0));
    expect(ColoringTool.marker.strokeWidth, equals(36.0));
    expect(ColoringTool.eraser.strokeWidth, equals(68.0));
    // Bucket applies Fills, not strokes, so it has no stroke width.
      expect(ColoringTool.bucket.strokeWidth, isNull);
    },
  );

  test(
    'selecting a Tool and a Colour are independent and play the pick cue',
    () {
    final blueIndex = controller.colours.indexWhere((c) => c.id == 'blue');
    controller.selectColour(blueIndex);
    expect(controller.selectedColour.id, equals('blue'));
    expect(controller.selectedTool, equals(ColoringTool.crayon));
    expect(audio.played.last.cue, equals(SoundCue.crayonPick));

    controller.selectTool(ColoringTool.pencil);
    expect(controller.selectedTool, equals(ColoringTool.pencil));
    expect(controller.selectedColour.id, equals('blue'));
    expect(audio.played.last.cue, equals(SoundCue.crayonPick));

    // Re-selecting the current values is a no-op (no extra cue).
    final cueCount = audio.played.length;
    controller.selectTool(ColoringTool.pencil);
    controller.selectColour(blueIndex);
    controller.selectColour(-1);
    controller.selectColour(99);
    expect(audio.played, hasLength(cueCount));
    },
  );

  test('tool and colour persist across page flips', () {
    controller.selectTool(ColoringTool.marker);
    controller.selectColour(
      controller.colours.indexWhere((c) => c.id == 'purple'),
    );

    controller.nextPage();
    expect(controller.selectedTool, equals(ColoringTool.marker));
    expect(controller.selectedColour.id, equals('purple'));

    controller.nextPage();
    controller.previousPage();
    controller.previousPage();
    expect(controller.selectedTool, equals(ColoringTool.marker));
    expect(controller.selectedColour.id, equals('purple'));
  });

  test('every starter coloring page has distinct regions inside the paper sheet', () {
    for (final page in ColoringPageCatalog.pages) {
      expect(
        page.subjectRegions.length,
        greaterThanOrEqualTo(5),
        reason: page.id.name,
      );
      final ids = page.regions.map((r) => r.id).toSet();
      expect(ids.length, equals(page.regions.length), reason: page.id.name);
      for (final region in page.regions) {
        final bounds = region.path.getBounds();
        expect(
          ColoringPageCatalog.paperRect.contains(bounds.topLeft),
          isTrue,
          reason:
              '${page.id.name}.${region.id} topLeft must lie within paperRect',
        );
        expect(
          ColoringPageCatalog.paperRect.contains(bounds.bottomRight),
          isTrue,
          reason:
              '${page.id.name}.${region.id} bottomRight must lie within paperRect',
        );
      }
    }
  });

  test('magic inside-the-lines stroke stays bound to its starting region even when dragging outside', () {
    // Center of Smiling Sun face is (683, 360).
    const sunCenter = Offset(683, 360);
    expect(controller.hitTestRegion(sunCenter)?.id, equals('sunFace'));

    controller.handlePointerDown(1, sunCenter);
    // Drag far outside the sun face into the cloud/sky area.
    controller.handlePointerMove(1, const Offset(418, 488));
    controller.handlePointerMove(1, const Offset(300, 150));
    controller.handlePointerUp(1, const Offset(300, 150));

    expect(controller.currentPageStrokes, hasLength(1));
    final stroke = controller.currentPageStrokes.single;
    expect(stroke.regionId, equals('sunFace'));
    expect(stroke.tool, equals(ColoringTool.crayon));
    expect(stroke.strokeWidth, equals(58.0));
    expect(stroke.pointCount, equals(3));
    expect(controller.regionCoverage('sunFace'), greaterThan(0));
    expect(controller.regionCoverage('leftCloud'), equals(0));
  });

  test('pencil and marker strokes record their Tool, width and colour', () {
    controller.selectTool(ColoringTool.pencil);
    controller.selectColour(
      controller.colours.indexWhere((c) => c.id == 'green'),
    );
    controller.handlePointerDown(1, const Offset(683, 360));
    controller.handlePointerUp(1);
    var stroke = controller.currentPageStrokes.last;
    expect(stroke.tool, equals(ColoringTool.pencil));
    expect(stroke.strokeWidth, equals(20.0));
    expect(stroke.color, equals(controller.selectedColour.color));

    controller.selectTool(ColoringTool.marker);
    controller.selectColour(
      controller.colours.indexWhere((c) => c.id == 'blue'),
    );
    controller.handlePointerDown(2, const Offset(683, 360));
    controller.handlePointerMove(2, const Offset(700, 370));
    controller.handlePointerUp(2);
    stroke = controller.currentPageStrokes.last;
    expect(stroke.tool, equals(ColoringTool.marker));
    expect(stroke.strokeWidth, equals(36.0));
    expect(stroke.color, equals(controller.selectedColour.color));
    expect(stroke.pointCount, equals(2));
  });

  test('pencil and marker strokes are region-bound, clipped by binding, and count toward coverage', () {
    // Pencil dragged outside its starting region still records clipped points
    // and only the starting region gains coverage.
    controller.selectTool(ColoringTool.pencil);
    controller.handlePointerDown(1, const Offset(683, 360));
    controller.handlePointerMove(1, const Offset(418, 488));
    controller.handlePointerMove(1, const Offset(300, 150));
    controller.handlePointerUp(1, const Offset(300, 150));
    var stroke = controller.currentPageStrokes.single;
    expect(stroke.regionId, equals('sunFace'));
    expect(stroke.pointCount, equals(3));
    expect(controller.regionCoverage('sunFace'), greaterThan(0));
    expect(controller.regionCoverage('leftCloud'), equals(0));

    // Marker strokes count toward the same coverage threshold: paint the
    // two small test circles with marker strokes to complete both regions.
    final twoRegionPage = ColoringPageDefinition(
      id: ColoringPageId.sun,
      accessibilityLabel: 'Mini Test Page',
      regions: [
        ColoringRegion(
          id: 'bg',
          path: Path()..addRect(ColoringPageCatalog.artRect),
          isBackground: true,
        ),
        ColoringRegion(
          id: 'leftCircle',
          path: Path()
            ..addOval(
              Rect.fromCircle(center: const Offset(450, 400), radius: 50),
            ),
        ),
        ColoringRegion(
          id: 'rightCircle',
          path: Path()
            ..addOval(
              Rect.fromCircle(center: const Offset(750, 400), radius: 50),
            ),
        ),
      ],
    );
    final custom = ColoringController(
      audio: audio,
      clock: clock,
      parentSettings: parentSettings,
      pages: [twoRegionPage],
    );
    addTearDown(custom.dispose);
    custom.selectTool(ColoringTool.marker);
    custom.handlePointerDown(1, const Offset(430, 400));
    custom.handlePointerMove(1, const Offset(470, 400));
    custom.handlePointerMove(1, const Offset(470, 380));
    custom.handlePointerMove(1, const Offset(430, 380));
    custom.handlePointerMove(1, const Offset(430, 420));
    custom.handlePointerMove(1, const Offset(470, 420));
    custom.handlePointerMove(1, const Offset(450, 400));
    custom.handlePointerUp(1);
    expect(custom.coloredSubjectRegionCount, equals(1));
    custom.handlePointerDown(2, const Offset(730, 400));
    custom.handlePointerMove(2, const Offset(770, 400));
    custom.handlePointerMove(2, const Offset(770, 380));
    custom.handlePointerMove(2, const Offset(730, 380));
    custom.handlePointerMove(2, const Offset(730, 420));
    custom.handlePointerMove(2, const Offset(770, 420));
    custom.handlePointerMove(2, const Offset(750, 400));
    custom.handlePointerUp(2);
    expect(custom.coloredSubjectRegionCount, equals(2));
    expect(
      custom.currentPageStrokes.every((s) => s.tool == ColoringTool.marker),
      isTrue,
    );
  });

  test(
    'a Pencil stroke completing a Region reaches the 35% completion threshold',
    () {
      final custom = ColoringController(
        audio: audio,
        clock: clock,
        parentSettings: parentSettings,
        pages: [_miniTwoRegionPage()],
      );
      addTearDown(custom.dispose);

      custom.selectTool(ColoringTool.pencil);
      custom.handlePointerDown(1, const Offset(418, 368));
      custom.handlePointerMove(1, const Offset(482, 368));
      custom.handlePointerMove(1, const Offset(482, 432));
      custom.handlePointerMove(1, const Offset(418, 432));
      custom.handlePointerMove(1, const Offset(418, 368));
      custom.handlePointerMove(1, const Offset(450, 400));
      custom.handlePointerUp(1);

      expect(
        custom.currentPageStrokes.single.tool,
        equals(ColoringTool.pencil),
      );
      expect(custom.currentPageStrokes.single.strokeWidth, equals(20.0));
      expect(custom.regionCoverage('leftCircle'), greaterThanOrEqualTo(0.35));
      expect(custom.coloredSubjectRegionCount, equals(1));
    },
  );

  test('eraser is a Tool with paper-cream colour and width 68 that removes coverage', () {
    controller.handlePointerDown(1, const Offset(683, 360));
    controller.handlePointerUp(1);
    expect(controller.regionCoverage('sunFace'), greaterThan(0));

    controller.selectTool(ColoringTool.eraser);
    controller.handlePointerDown(2, const Offset(683, 360));
    controller.handlePointerUp(2);
    final stroke = controller.currentPageStrokes.last;
    expect(stroke.tool, equals(ColoringTool.eraser));
    expect(stroke.isEraser, isTrue);
    expect(stroke.strokeWidth, equals(68.0));
    expect(stroke.color, equals(const Color(0xFFFAF4E6)));
    expect(controller.regionCoverage('sunFace'), lessThan(0.35));
  });

  test('bucket fill replaces all strokes in the tapped Region with the current Colour and is instantaneous', () {
    // Strokes in two different Regions on the Smiling Sun page.
    controller.handlePointerDown(1, const Offset(683, 360)); // sunFace
    controller.handlePointerMove(1, const Offset(700, 380));
    controller.handlePointerUp(1);
    controller.handlePointerDown(2, const Offset(418, 488)); // leftCloud
    controller.handlePointerUp(2);
    expect(controller.currentPageStrokes, hasLength(2));

    controller.selectTool(ColoringTool.bucket);
    controller.selectColour(
      controller.colours.indexWhere((c) => c.id == 'blue'),
    );
    audio.played.clear();

    controller.handlePointerDown(3, const Offset(683, 360));
    // A Fill lands on pointer down: no active stroke is held, so a drag
    // afterwards draws nothing and adds no second Fill.
    expect(controller.hasActiveStroke, isFalse);
    controller.handlePointerMove(3, const Offset(720, 390));
    controller.handlePointerUp(3, const Offset(720, 390));

    expect(controller.currentPageFills, hasLength(1));
    final fill = controller.currentPageFills.single;
    expect(fill.regionId, equals('sunFace'));
    expect(fill.color, equals(controller.selectedColour.color));
    // Every stroke in the tapped Region is replaced; other Regions keep theirs.
    expect(
      controller.currentPageStrokes.where((s) => s.regionId == 'sunFace'),
      isEmpty,
    );
    expect(
      controller.currentPageStrokes.where((s) => s.regionId == 'leftCloud'),
      hasLength(1),
    );
    expect(controller.hasAnyArtworkOnCurrentPage, isTrue);
    expect(audio.played.map((e) => e.cue), contains(SoundCue.bucketFill));
    expect(
      audio.played.map((e) => e.cue),
      isNot(contains(SoundCue.crayonStroke)),
    );
  });

  test('bucket fill uses the Colour selected at tap time and replaces a previous Fill', () {
    controller.selectTool(ColoringTool.bucket);
    controller.selectColour(
      controller.colours.indexWhere((c) => c.id == 'red'),
    );
    controller.handlePointerDown(1, const Offset(683, 360));
    controller.handlePointerUp(1);
    expect(
      controller.currentPageFills.single.color,
      equals(const Color(0xFFE54B3C)),
    );

    // Changing Colour (Tool unchanged) changes the next Fill, and re-tapping
    // the same Region replaces rather than stacks Fills.
    controller.selectColour(
      controller.colours.indexWhere((c) => c.id == 'green'),
    );
    controller.handlePointerDown(2, const Offset(683, 360));
    expect(controller.currentPageFills, hasLength(1));
    expect(controller.currentPageFills.single.regionId, equals('sunFace'));
    expect(
      controller.currentPageFills.single.color,
      equals(const Color(0xFF56A85E)),
    );
    expect(controller.selectedTool, equals(ColoringTool.bucket));
  });

  test('bucket fill on a subject Region completes it at 100% coverage and celebrates the page', () {
    final custom = ColoringController(
      audio: audio,
      clock: clock,
      parentSettings: parentSettings,
      pages: [_miniTwoRegionPage()],
    );
    addTearDown(custom.dispose);
    final events = <ColoringEffectEvent>[];
    final sub = custom.effects.listen(events.add);
    addTearDown(sub.cancel);

    custom.selectTool(ColoringTool.bucket);
    custom.handlePointerDown(1, const Offset(450, 400));
    custom.handlePointerUp(1);
    expect(custom.currentPageFills, hasLength(1));
    expect(custom.regionCoverage('leftCircle'), equals(1.0));
    expect(custom.coloredSubjectRegionCount, equals(1));
    expect(custom.hasCurrentPageCelebrated, isFalse);
    expect(
      events.where((e) => e.type == ColoringEffectType.regionCompleted),
      hasLength(1),
    );

    custom.handlePointerDown(2, const Offset(750, 400));
    expect(custom.coloredSubjectRegionCount, equals(2));
    expect(custom.regionCoverage('rightCircle'), equals(1.0));
    expect(custom.hasCurrentPageCelebrated, isTrue);
    expect(custom.isCelebrating, isTrue);
    expect(
      audio.played.map((e) => e.cue),
      containsAll([SoundCue.celebrationFanfare, praiseCues.first]),
    );
    expect(
      events.map((e) => e.type),
      contains(ColoringEffectType.pageCelebration),
    );
  });

  test(
    'bucket fill on a subject Region subdues regionCompleted in Quiet Mode',
    () {
    parentSettings.setQuietMode(true);
    final custom = ColoringController(
      audio: audio,
      clock: clock,
      parentSettings: parentSettings,
      pages: [_miniTwoRegionPage()],
    );
    addTearDown(custom.dispose);
    final events = <ColoringEffectEvent>[];
    final sub = custom.effects.listen(events.add);
    addTearDown(sub.cancel);

    custom.selectTool(ColoringTool.bucket);
    custom.handlePointerDown(1, const Offset(450, 400));
    expect(custom.regionCoverage('leftCircle'), equals(1.0));
      final completed = events.where(
        (e) => e.type == ColoringEffectType.regionCompleted,
      );
    expect(completed, hasLength(1));
    expect(completed.single.subdued, isTrue);
    },
  );

  test('bucket fill on a background Region fills but does not count toward page celebration', () {
    final custom = ColoringController(
      audio: audio,
      clock: clock,
      parentSettings: parentSettings,
      pages: [_miniTwoRegionPage()],
    );
    addTearDown(custom.dispose);

    custom.selectTool(ColoringTool.bucket);
    // (600, 400) is inside the background rect but outside both circles.
    custom.handlePointerDown(1, const Offset(600, 400));
    expect(custom.currentPageFills, hasLength(1));
    expect(custom.currentPageFills.single.regionId, equals('bg'));
    expect(custom.coloredSubjectRegionCount, equals(0));
    expect(custom.hasCurrentPageCelebrated, isFalse);
    expect(custom.isCelebrating, isFalse);
    expect(
      audio.played.map((e) => e.cue),
      isNot(contains(SoundCue.celebrationFanfare)),
    );

    // Filling both subject Regions afterwards still celebrates exactly once.
    custom.handlePointerUp(1);
    custom.handlePointerDown(2, const Offset(450, 400));
    custom.handlePointerUp(2);
    expect(custom.hasCurrentPageCelebrated, isFalse);
    custom.handlePointerDown(3, const Offset(750, 400));
    expect(custom.hasCurrentPageCelebrated, isTrue);
    expect(custom.currentPageFills, hasLength(3));
  });

  test('bucket fill outside any Region is a no-op', () {
    controller.selectTool(ColoringTool.bucket);
    audio.played.clear();
    final events = <ColoringEffectEvent>[];
    final sub = controller.effects.listen(events.add);
    addTearDown(sub.cancel);

    // (100, 100) is outside the paper and every Region.
    controller.handlePointerDown(1, const Offset(100, 100));
    controller.handlePointerUp(1, const Offset(100, 100));

    expect(controller.currentPageFills, isEmpty);
    expect(controller.currentPageStrokes, isEmpty);
    expect(controller.hasActiveStroke, isFalse);
    expect(audio.played, isEmpty);
    expect(events, isEmpty);
  });

  test('bucket fill plays only the bucket-fill cue and does not affect stroke cues', () {
    controller.selectTool(ColoringTool.bucket);
    audio.played.clear();
    controller.handlePointerDown(1, const Offset(683, 360));
    controller.handlePointerUp(1);
    expect(audio.played.map((e) => e.cue), equals([SoundCue.bucketFill]));

    // A stroke immediately afterwards still plays crayonStroke (the Fill
    // neither used nor consumed the stroke-cue cooldown).
    controller.selectTool(ColoringTool.crayon);
    audio.played.clear();
    controller.handlePointerDown(2, const Offset(683, 360));
    expect(audio.played.last.cue, equals(SoundCue.crayonStroke));
    controller.handlePointerUp(2);
  });

  test('bucket fill while sleeping in Wind-Down emits sleepy Zzz and applies no Fill', () {
    final events = <ColoringEffectEvent>[];
    final sub = controller.effects.listen(events.add);
    addTearDown(sub.cancel);

    controller.selectTool(ColoringTool.bucket);
    parentSettings.triggerWindDownNow();
    expect(controller.isSleeping, isTrue);

    audio.played.clear();
    events.clear();
    controller.handlePointerDown(1, const Offset(683, 360));
    expect(controller.currentPageFills, isEmpty);
    expect(controller.currentPageStrokes, isEmpty);
    expect(audio.played.map((e) => e.cue), equals([SoundCue.windDownYawn]));
    expect(events.map((e) => e.type), equals([ColoringEffectType.sleepyZzz]));

    parentSettings.wakeUp();
    expect(controller.isSleeping, isFalse);
  });

  test('only the first pointer draws: a second pointer is fully ignored', () {
    const sunCenter = Offset(683, 360);
    const leftCloudCenter = Offset(418, 488);

    controller.handlePointerDown(10, leftCloudCenter);
    expect(controller.hasActiveStroke, isTrue);

    // Second pointer down/move/up/cancel creates no stroke and does not
    // disturb the first stroke.
    controller.handlePointerDown(11, sunCenter);
    controller.handlePointerMove(11, const Offset(710, 370));
    controller.handlePointerUp(11);
    expect(controller.hasActiveStroke, isTrue);
    controller.handlePointerMove(10, const Offset(430, 500));
    controller.handlePointerCancel(11);
    expect(controller.hasActiveStroke, isTrue);
    controller.handlePointerUp(10);

    expect(controller.hasActiveStroke, isFalse);
    expect(controller.currentPageStrokes, hasLength(1));
    expect(controller.currentPageStrokes.single.regionId, equals('leftCloud'));
    expect(controller.currentPageStrokes.single.pointCount, equals(2));

    // Once the first pointer lifts, the next pointer may draw.
    controller.handlePointerDown(11, sunCenter);
    controller.handlePointerUp(11);
    expect(controller.currentPageStrokes, hasLength(2));
    expect(controller.currentPageStrokes.last.regionId, equals('sunFace'));
  });

  test(
    'only the first pointer is claimed even when it misses every Region',
    () {
      const sunCenter = Offset(683, 360);

      // First pointer down misses every Region, so no stroke starts, but the
      // pointer still claims first-pointer-only until it lifts.
      controller.handlePointerDown(10, const Offset(100, 100));
      expect(controller.hasActiveStroke, isFalse);

      controller.handlePointerDown(11, sunCenter);
      controller.handlePointerMove(11, const Offset(710, 370));
      controller.handlePointerUp(11);
      expect(controller.currentPageStrokes, isEmpty);
      expect(controller.hasActiveStroke, isFalse);

      // Lifting the claiming pointer releases first-pointer-only.
      controller.handlePointerUp(10);
      controller.handlePointerDown(11, sunCenter);
      expect(controller.hasActiveStroke, isTrue);
      controller.handlePointerUp(11);
      expect(controller.currentPageStrokes, hasLength(1));
      expect(controller.currentPageStrokes.single.regionId, equals('sunFace'));

      // A cancel also releases a claim made by a pointer that missed.
      controller.handlePointerDown(10, const Offset(100, 100));
      controller.handlePointerDown(11, sunCenter);
      expect(controller.currentPageStrokes, hasLength(1));
      controller.handlePointerCancel(10);
      controller.handlePointerDown(11, sunCenter);
      expect(controller.hasActiveStroke, isTrue);
      controller.handlePointerUp(11);
      expect(controller.currentPageStrokes, hasLength(2));
    },
  );

  test(
    'a Bucket-first pointer still claims first-pointer-only until it lifts',
    () {
      const sunCenter = Offset(683, 360);

      controller.selectTool(ColoringTool.bucket);
      controller.handlePointerDown(1, sunCenter);
      expect(controller.currentPageFills, hasLength(1));
      expect(controller.hasActiveStroke, isFalse);

      // The first pointer still holds the claim, so a second pointer
      // (even with a stroke Tool selected) draws nothing.
      controller.selectTool(ColoringTool.crayon);
      controller.handlePointerDown(2, sunCenter);
      controller.handlePointerMove(2, const Offset(710, 370));
      expect(controller.hasActiveStroke, isFalse);
      expect(controller.currentPageStrokes, isEmpty);

      // Lifting the Bucket pointer releases the claim.
      controller.handlePointerUp(1);
      controller.handlePointerDown(2, sunCenter);
      expect(controller.hasActiveStroke, isTrue);
      controller.handlePointerUp(2);
      expect(controller.currentPageStrokes, hasLength(1));
    },
  );

  test('a Bucket miss also claims first-pointer-only until it lifts', () {
    const sunCenter = Offset(683, 360);

    controller.selectTool(ColoringTool.bucket);
    controller.handlePointerDown(1, const Offset(100, 100));
    expect(controller.currentPageFills, isEmpty);

    controller.selectTool(ColoringTool.crayon);
    controller.handlePointerDown(2, sunCenter);
    expect(controller.hasActiveStroke, isFalse);
    expect(controller.currentPageStrokes, isEmpty);

    controller.handlePointerCancel(1);
    controller.handlePointerDown(2, sunCenter);
    expect(controller.hasActiveStroke, isTrue);
    controller.handlePointerUp(2);
    expect(controller.currentPageStrokes, hasLength(1));
  });

  test('Bucket on a second pointer is ignored while Wind-Down is pending and the first stroke still finishes', () {
    const sunCenter = Offset(683, 360);
    const leftCloudCenter = Offset(418, 488);

    controller.handlePointerDown(1, sunCenter);
    parentSettings.triggerWindDownNow();
    expect(controller.isWindDownPending, isTrue);
    expect(controller.isSleeping, isFalse);

    controller.selectTool(ColoringTool.bucket);
    audio.played.clear();
    controller.handlePointerDown(2, leftCloudCenter);
    controller.handlePointerUp(2);
    expect(controller.currentPageFills, isEmpty);
    expect(controller.hasActiveStroke, isTrue);
    expect(controller.currentPageStrokes.single.pointCount, equals(1));
    expect(audio.played, isNot(containsAll([SoundCue.bucketFill])));

    controller.handlePointerUp(1);
    expect(controller.isSleeping, isTrue);
    expect(controller.currentPageStrokes, hasLength(1));
    expect(controller.canUndo, isTrue);
    expect(controller.currentPageFills, isEmpty);
  });

  test('clearCurrentPage clears Fills and empties undo history for the current page only', () {
    _drawStroke(controller, 1, const Offset(683, 360));
    controller.nextPage();
    _drawStroke(controller, 2, const Offset(683, 356));

    controller.selectTool(ColoringTool.bucket);
    controller.handlePointerDown(3, const Offset(683, 356));
    expect(controller.currentPageStrokes, isEmpty);
    expect(controller.currentPageFills, hasLength(1));
    expect(controller.canUndo, isTrue);

    controller.clearCurrentPage();
    expect(controller.currentPageStrokes, isEmpty);
    expect(controller.currentPageFills, isEmpty);
    expect(controller.hasAnyArtworkOnCurrentPage, isFalse);
    expect(controller.canUndo, isFalse);
    controller.undo();
    expect(controller.currentPageFills, isEmpty);
    expect(controller.canUndo, isFalse);

    // The other page keeps its stroke and undo history.
    controller.previousPage();
    expect(controller.currentPageStrokes, hasLength(1));
    expect(controller.canUndo, isTrue);
  });

  test(
    'crayon strokes carry the Crayon Tool so the renderer applies wax grain',
    () {
    // Default selection is Crayon; the stroke records that Tool, which is
    // the renderer's branch condition for the deterministic wax grain.
    controller.handlePointerDown(1, const Offset(683, 360));
    controller.handlePointerUp(1);
      expect(
        controller.currentPageStrokes.single.tool,
        equals(ColoringTool.crayon),
      );

    // Switching away and back keeps recording Crayon strokes whenever the
    // Crayon Tool is selected, regardless of Colour changes.
    controller.selectTool(ColoringTool.pencil);
    controller.handlePointerDown(2, const Offset(683, 360));
    controller.handlePointerUp(2);
      expect(
        controller.currentPageStrokes.last.tool,
        equals(ColoringTool.pencil),
      );
      expect(
        controller.currentPageStrokes.last.tool,
        isNot(equals(ColoringTool.crayon)),
      );

    controller.selectTool(ColoringTool.crayon);
      controller.selectColour(
        controller.colours.indexWhere((c) => c.id == 'blue'),
      );
    controller.handlePointerDown(3, const Offset(683, 360));
    controller.handlePointerUp(3);
      expect(
        controller.currentPageStrokes.last.tool,
        equals(ColoringTool.crayon),
      );

    // Marker and Eraser strokes never carry the Crayon Tool, so they stay
    // clean and solid.
    controller.selectTool(ColoringTool.marker);
    controller.handlePointerDown(4, const Offset(683, 360));
    controller.handlePointerUp(4);
      expect(
        controller.currentPageStrokes.last.tool,
        equals(ColoringTool.marker),
      );

    controller.selectTool(ColoringTool.eraser);
    controller.handlePointerDown(5, const Offset(683, 360));
    controller.handlePointerUp(5);
      expect(
        controller.currentPageStrokes.last.tool,
        equals(ColoringTool.eraser),
      );
    },
  );

  test('pencil and marker reuse the stroke cue with its cooldown', () {
    controller.selectTool(ColoringTool.pencil);
    audio.played.clear();
    controller.handlePointerDown(1, const Offset(683, 360));
    expect(audio.played.last.cue, equals(SoundCue.crayonStroke));
    controller.handlePointerUp(1);
    // Within the cooldown a second stroke plays no further cue.
    controller.handlePointerDown(2, const Offset(683, 360));
    expect(
      audio.played.where((e) => e.cue == SoundCue.crayonStroke),
      hasLength(1),
    );
    controller.handlePointerUp(2);
  });

  test('marker strokes reuse the stroke cue with its cooldown', () {
    controller.selectTool(ColoringTool.marker);
    audio.played.clear();
    controller.handlePointerDown(1, const Offset(683, 360));
    expect(audio.played.last.cue, equals(SoundCue.crayonStroke));
    controller.handlePointerUp(1);
    // Within the cooldown a second stroke plays no further cue.
    controller.handlePointerDown(2, const Offset(683, 360));
    expect(
      audio.played.where((e) => e.cue == SoundCue.crayonStroke),
      hasLength(1),
    );
    controller.handlePointerUp(2);
  });

  test('erasing over a Fill removes coverage samples and can un-complete the Region', () {
    final custom = ColoringController(
      audio: audio,
      clock: clock,
      parentSettings: parentSettings,
      pages: [_miniTwoRegionPage()],
    );
    addTearDown(custom.dispose);

    custom.selectTool(ColoringTool.bucket);
    custom.handlePointerDown(1, const Offset(450, 400));
    custom.handlePointerUp(1);
    expect(custom.currentPageFills, hasLength(1));
    expect(custom.regionCoverage('leftCircle'), equals(1.0));
    expect(custom.coloredSubjectRegionCount, equals(1));

    custom.selectTool(ColoringTool.eraser);
    custom.handlePointerDown(2, const Offset(450, 400));
    custom.handlePointerMove(2, const Offset(415, 365));
    custom.handlePointerMove(2, const Offset(475, 365));
    custom.handlePointerMove(2, const Offset(475, 425));
    custom.handlePointerMove(2, const Offset(415, 425));
    custom.handlePointerUp(2);

    // Coverage is erased away, but the Fill itself is still rendered: only
    // coverage samples and completion are affected, not the Fill artwork.
    expect(custom.regionCoverage('leftCircle'), equals(0.0));
    expect(custom.coloredSubjectRegionCount, equals(0));
    expect(custom.currentPageFills, hasLength(1));
    expect(custom.currentPageStrokes, hasLength(1));
    expect(custom.currentPageStrokes.single.tool, equals(ColoringTool.eraser));
  });

  test(
    'page flipping wraps around all pages and preserves strokes per page',
    () {
    controller.handlePointerDown(1, const Offset(683, 360));
    controller.handlePointerUp(1);
    expect(controller.currentPageStrokes, hasLength(1));

    controller.nextPage();
    expect(controller.currentPageIndex, equals(1));
    expect(controller.currentPage.id, equals(ColoringPageId.butterfly));
    expect(controller.currentPageStrokes, isEmpty);
    expect(audio.played.last.cue, equals(SoundCue.coloringPageFlip));

    controller.previousPage();
    expect(controller.currentPageIndex, equals(0));
    expect(controller.currentPageStrokes, hasLength(1));

    // Wrapping backward from first page lands on last page (Rainbow).
    controller.previousPage();
    expect(controller.currentPageIndex, equals(controller.pages.length - 1));
    expect(controller.currentPage.id, equals(ColoringPageId.rainbow));

    // Wrapping forward from last page lands on first page.
    controller.nextPage();
    expect(controller.currentPageIndex, equals(0));
    },
  );

  test(
    'clearCurrentPage clears only the active page and resets celebration state',
    () {
    controller.handlePointerDown(1, const Offset(683, 360));
    controller.handlePointerUp(1);
    controller.nextPage();
    controller.handlePointerDown(2, const Offset(683, 356));
    controller.handlePointerUp(2);
    expect(controller.currentPageStrokes, hasLength(1));

    controller.clearCurrentPage();
    expect(controller.currentPageStrokes, isEmpty);
    expect(controller.hasAnyStrokesOnCurrentPage, isFalse);
    expect(audio.played.last.cue, equals(SoundCue.coloringPageFlip));

    // Page 0 artwork remains intact.
    controller.previousPage();
    expect(controller.currentPageStrokes, hasLength(1));
    },
  );

  test('coloring all foreground subject regions triggers celebration fanfare, praise, and stars once per page', () {
    final twoRegionPage = ColoringPageDefinition(
      id: ColoringPageId.sun,
      accessibilityLabel: 'Mini Test Page',
      regions: [
        ColoringRegion(
          id: 'bg',
          path: Path()..addRect(ColoringPageCatalog.artRect),
          isBackground: true,
        ),
        ColoringRegion(
          id: 'leftCircle',
          path: Path()
            ..addOval(
              Rect.fromCircle(center: const Offset(450, 400), radius: 50),
            ),
        ),
        ColoringRegion(
          id: 'rightCircle',
          path: Path()
            ..addOval(
              Rect.fromCircle(center: const Offset(750, 400), radius: 50),
            ),
        ),
      ],
    );

    final custom = ColoringController(
      audio: audio,
      clock: clock,
      parentSettings: parentSettings,
      pages: [twoRegionPage],
    );
    addTearDown(custom.dispose);

    final events = <ColoringEffectEvent>[];
    final sub = custom.effects.listen(events.add);
    addTearDown(sub.cancel);

    // Paint across leftCircle
    custom.handlePointerDown(1, const Offset(430, 400));
    custom.handlePointerMove(1, const Offset(470, 400));
    custom.handlePointerMove(1, const Offset(450, 380));
    custom.handlePointerMove(1, const Offset(450, 420));
    custom.handlePointerUp(1);
    expect(custom.coloredSubjectRegionCount, equals(1));
    expect(custom.hasCurrentPageCelebrated, isFalse);

    // Paint across rightCircle -> completes all subject regions (without needing bg!)
    custom.handlePointerDown(2, const Offset(730, 400));
    custom.handlePointerMove(2, const Offset(770, 400));
    custom.handlePointerMove(2, const Offset(750, 380));
    custom.handlePointerMove(2, const Offset(750, 420));
    custom.handlePointerUp(2);

    expect(custom.coloredSubjectRegionCount, equals(2));
    expect(custom.hasCurrentPageCelebrated, isTrue);
    expect(custom.isCelebrating, isTrue);
    expect(
      audio.played.map((e) => e.cue),
      containsAll([SoundCue.celebrationFanfare, praiseCues.first]),
    );
    expect(
      events.map((e) => e.type),
      contains(ColoringEffectType.pageCelebration),
    );

    // Subsequent strokes do not re-trigger celebration.
    audio.played.clear();
    custom.handlePointerDown(3, const Offset(450, 400));
    custom.handlePointerUp(3);
    expect(
      audio.played.map((e) => e.cue),
      isNot(contains(SoundCue.celebrationFanfare)),
    );

    // Celebration flag expires after celebrationDuration.
    clock.advance(ColoringController.celebrationDuration);
    custom.tick();
    expect(custom.isCelebrating, isFalse);
  });

  test('Wind-Down defers sleep during an active stroke, sleeps on release, and emits sleepy Zzz on tap', () {
    final events = <ColoringEffectEvent>[];
    final sub = controller.effects.listen(events.add);
    addTearDown(sub.cancel);

    controller.handlePointerDown(1, const Offset(683, 360));
    parentSettings.triggerWindDownNow();
    expect(controller.isSleeping, isFalse);
    expect(controller.isWindDownPending, isTrue);

    controller.handlePointerUp(1);
    expect(controller.isSleeping, isTrue);
    expect(controller.isWindDownPending, isFalse);

    audio.played.clear();
    events.clear();
    controller.handlePointerDown(2, const Offset(683, 360));
    controller.handlePointerDown(3, const Offset(683, 360));
    expect(
      audio.played.map((e) => e.cue),
      equals([SoundCue.windDownYawn, SoundCue.windDownChime]),
    );
    expect(
      events.map((e) => e.type),
      equals([ColoringEffectType.sleepyZzz, ColoringEffectType.sleepyZzz]),
    );

    parentSettings.wakeUp();
    expect(controller.isSleeping, isFalse);
  });

  test('Wind-Down enters sleep when clearing or flipping pages during an active stroke', () {
    controller.handlePointerDown(1, const Offset(683, 360));
    parentSettings.triggerWindDownNow();
    expect(controller.isWindDownPending, isTrue);

    controller.nextPage();
    expect(controller.isSleeping, isTrue);
    expect(controller.isWindDownPending, isFalse);
    expect(controller.hasActiveStroke, isFalse);

    parentSettings.wakeUp();
    controller.handlePointerDown(2, const Offset(683, 360));
    parentSettings.triggerWindDownNow();
    expect(controller.isWindDownPending, isTrue);

    controller.clearCurrentPage();
    expect(controller.isSleeping, isTrue);
    expect(controller.isWindDownPending, isFalse);
    expect(controller.hasActiveStroke, isFalse);
  });

  test('flipping pages cancels an in-progress stroke without making it undoable', () {
    controller.handlePointerDown(1, const Offset(683, 360));
    controller.handlePointerMove(1, const Offset(700, 380));
    expect(controller.hasActiveStroke, isTrue);
    expect(controller.currentPageStrokes, hasLength(1));

    controller.nextPage();
    expect(controller.hasActiveStroke, isFalse);
    expect(controller.currentPageIndex, equals(1));

    // Back on the original page, the partial stroke is gone and there
    // is no undo step for it.
    controller.previousPage();
    expect(controller.currentPageStrokes, isEmpty);
    expect(controller.canUndo, isFalse);
  });

  test('sleep cancels an in-progress stroke without making it undoable', () {
    controller.handlePointerDown(1, const Offset(683, 360));
    controller.handlePointerMove(1, const Offset(700, 380));
    parentSettings.triggerWindDownNow();
    expect(controller.isWindDownPending, isTrue);

    controller.nextPage();
    expect(controller.isSleeping, isTrue);
    expect(controller.hasActiveStroke, isFalse);

    parentSettings.wakeUp();
    controller.previousPage();
    expect(controller.currentPageStrokes, isEmpty);
    expect(controller.canUndo, isFalse);
  });

  test('undo removes completed strokes one step at a time, most recent first, silently', () {
    expect(controller.canUndo, isFalse);
    _drawStroke(controller, 1, const Offset(683, 360), [
      const Offset(700, 380),
    ]);
    _drawStroke(controller, 2, const Offset(418, 488));
    expect(controller.currentPageStrokes, hasLength(2));
    expect(controller.canUndo, isTrue);

    final cueCount = audio.played.length;
    controller.undo();
    expect(controller.currentPageStrokes, hasLength(1));
    expect(controller.currentPageStrokes.single.regionId, equals('sunFace'));
    expect(controller.canUndo, isTrue);

    controller.undo();
    expect(controller.currentPageStrokes, isEmpty);
    expect(controller.canUndo, isFalse);
    // Undo plays no audio cue.
    expect(audio.played, hasLength(cueCount));
  });

  test('undo is a silent no-op when the current page history is empty', () {
    expect(controller.canUndo, isFalse);
    controller.undo();
    expect(controller.currentPageStrokes, isEmpty);
    expect(controller.currentPageFills, isEmpty);
    expect(controller.canUndo, isFalse);
    expect(audio.played, isEmpty);
  });

  test('undo does not act on an in-progress stroke', () {
    _drawStroke(controller, 1, const Offset(683, 360));
    expect(controller.canUndo, isTrue);

    controller.handlePointerDown(2, const Offset(418, 488));
    controller.handlePointerMove(2, const Offset(430, 500));
    expect(controller.hasActiveStroke, isTrue);
    // The in-progress stroke is not yet an undo step.
    controller.undo();
    expect(controller.hasActiveStroke, isTrue);
    expect(controller.currentPageStrokes, hasLength(2));
    expect(controller.canUndo, isTrue);

    controller.handlePointerUp(2);
    controller.undo();
    expect(controller.currentPageStrokes, hasLength(1));
    expect(controller.currentPageStrokes.single.regionId, equals('sunFace'));
  });

  test('a stroke finished by pointer cancel is one undo step', () {
    controller.handlePointerDown(1, const Offset(683, 360));
    controller.handlePointerMove(1, const Offset(700, 380));
    controller.handlePointerCancel(1);
    expect(controller.hasActiveStroke, isFalse);
    expect(controller.currentPageStrokes, hasLength(1));
    expect(controller.canUndo, isTrue);

    controller.undo();
    expect(controller.currentPageStrokes, isEmpty);
    expect(controller.canUndo, isFalse);
  });

  test(
    'undoing a Fill restores the strokes it replaced and prior coverage',
    () {
    final custom = ColoringController(
      audio: audio,
      clock: clock,
      parentSettings: parentSettings,
      pages: [_miniTwoRegionPage()],
    );
    addTearDown(custom.dispose);

      _drawStroke(custom, 1, const Offset(450, 400), [
        const Offset(470, 400),
        const Offset(450, 380),
      ]);
    expect(custom.currentPageStrokes, hasLength(1));
    final strokeId = custom.currentPageStrokes.single.id;
    final coverageBeforeFill = custom.regionCoverage('leftCircle');
    expect(coverageBeforeFill, greaterThan(0));
    final completedBeforeFill = custom.coloredSubjectRegionCount;

    custom.selectTool(ColoringTool.bucket);
    custom.selectColour(custom.colours.indexWhere((c) => c.id == 'blue'));
    custom.handlePointerDown(2, const Offset(450, 400));
    expect(custom.currentPageFills, hasLength(1));
    expect(custom.currentPageStrokes, isEmpty);
    expect(custom.regionCoverage('leftCircle'), equals(1.0));
    // Completion was already earned by the stroke; the Fill keeps it.
    expect(custom.coloredSubjectRegionCount, equals(completedBeforeFill));

    final cueCount = audio.played.length;
    custom.undo();
    expect(audio.played, hasLength(cueCount));
    expect(custom.currentPageFills, isEmpty);
    expect(custom.currentPageStrokes, hasLength(1));
    expect(custom.currentPageStrokes.single.id, equals(strokeId));
    expect(custom.currentPageStrokes.single.pointCount, equals(3));
    expect(custom.regionCoverage('leftCircle'), equals(coverageBeforeFill));
    expect(custom.coloredSubjectRegionCount, equals(completedBeforeFill));

    // One more step removes the restored stroke itself.
    custom.undo();
    expect(custom.currentPageStrokes, isEmpty);
    expect(custom.canUndo, isFalse);
    },
  );

  test('undoing a stroke restores prior coverage and completion exactly', () {
    final custom = ColoringController(
      audio: audio,
      clock: clock,
      parentSettings: parentSettings,
      pages: [_miniTwoRegionPage()],
    );
    addTearDown(custom.dispose);

    _drawStroke(custom, 1, const Offset(430, 400), [
        const Offset(470, 400),
        const Offset(450, 380),
        const Offset(450, 420),
    ]);
    expect(custom.coloredSubjectRegionCount, equals(1));
    expect(custom.regionCoverage('leftCircle'), greaterThan(0.35));

    custom.undo();
    expect(custom.currentPageStrokes, isEmpty);
    expect(custom.coloredSubjectRegionCount, equals(0));
    expect(custom.regionCoverage('leftCircle'), equals(0));
    expect(custom.canUndo, isFalse);
  });

  test('undoing Fills removes them one step at a time', () {
    final custom = ColoringController(
      audio: audio,
      clock: clock,
      parentSettings: parentSettings,
      pages: [_miniTwoRegionPage()],
    );
    addTearDown(custom.dispose);

    custom.selectTool(ColoringTool.bucket);
    custom.selectColour(custom.colours.indexWhere((c) => c.id == 'red'));
    custom.handlePointerDown(1, const Offset(450, 400));
    custom.handlePointerUp(1);
    custom.selectColour(custom.colours.indexWhere((c) => c.id == 'blue'));
    custom.handlePointerDown(2, const Offset(750, 400));
    expect(custom.currentPageFills, hasLength(2));
    expect(custom.coloredSubjectRegionCount, equals(2));

    custom.undo();
    expect(custom.currentPageFills, hasLength(1));
    expect(custom.currentPageFills.single.regionId, equals('leftCircle'));
    expect(custom.regionCoverage('rightCircle'), equals(0));
    expect(custom.coloredSubjectRegionCount, equals(1));

    custom.undo();
    expect(custom.currentPageFills, isEmpty);
    expect(custom.coloredSubjectRegionCount, equals(0));
    expect(custom.canUndo, isFalse);
  });

  test('undo history is per page and flipping preserves each page history', () {
    _drawStroke(controller, 1, const Offset(683, 360));
    _drawStroke(controller, 2, const Offset(418, 488));
    expect(controller.canUndo, isTrue);

    controller.nextPage();
    expect(controller.currentPage.id, equals(ColoringPageId.butterfly));
    expect(controller.canUndo, isFalse);
    _drawStroke(controller, 3, const Offset(683, 356));
    expect(controller.canUndo, isTrue);

    // Undo only touches the current page.
    controller.undo();
    expect(controller.currentPageStrokes, isEmpty);
    expect(controller.canUndo, isFalse);

    controller.previousPage();
    expect(controller.currentPage.id, equals(ColoringPageId.sun));
    expect(controller.currentPageStrokes, hasLength(2));
    expect(controller.canUndo, isTrue);
    controller.undo();
    expect(controller.currentPageStrokes, hasLength(1));
    expect(controller.currentPageStrokes.single.regionId, equals('sunFace'));
  });

  test('clearCurrentPage clears artwork and undo history for the current page only', () {
    _drawStroke(controller, 1, const Offset(683, 360));
    controller.nextPage();
    _drawStroke(controller, 2, const Offset(683, 356));
    expect(controller.canUndo, isTrue);

    controller.clearCurrentPage();
    expect(controller.currentPageStrokes, isEmpty);
    expect(controller.canUndo, isFalse);
    controller.undo();
    expect(controller.currentPageStrokes, isEmpty);

    controller.previousPage();
    expect(controller.currentPageStrokes, hasLength(1));
    expect(controller.canUndo, isTrue);
    controller.undo();
    expect(controller.currentPageStrokes, isEmpty);
  });

  test('undo remains available and silent during Wind-Down sleep', () {
    _drawStroke(controller, 1, const Offset(683, 360));
    _drawStroke(controller, 2, const Offset(418, 488));

    parentSettings.triggerWindDownNow();
    expect(controller.isSleeping, isTrue);
    expect(controller.canUndo, isTrue);

    final cueCount = audio.played.length;
    controller.undo();
    expect(audio.played, hasLength(cueCount));
    expect(controller.currentPageStrokes, hasLength(1));
    expect(controller.currentPageStrokes.single.regionId, equals('sunFace'));
    controller.undo();
    expect(controller.currentPageStrokes, isEmpty);
    expect(controller.canUndo, isFalse);

    parentSettings.wakeUp();
    expect(controller.isSleeping, isFalse);
  });

  test('undo of a stroke completed just before sleep works after Wind-Down settles', () {
    controller.handlePointerDown(1, const Offset(683, 360));
    parentSettings.triggerWindDownNow();
    expect(controller.isWindDownPending, isTrue);
    controller.handlePointerUp(1);
    expect(controller.isSleeping, isTrue);
    expect(controller.canUndo, isTrue);

    controller.undo();
    expect(controller.currentPageStrokes, isEmpty);
    expect(controller.canUndo, isFalse);
  });
}
