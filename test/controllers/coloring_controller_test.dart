import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/coloring/coloring_pages.dart';
import 'package:playbox/controllers/coloring_controller.dart';
import 'package:playbox/controllers/parent_settings_controller.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/settings_store.dart';

import '../helpers/fake_audio_port.dart';
import '../helpers/fake_clock.dart';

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

  test('starts on the first coloring page with 8 starter pages and Red Crayon selected', () {
    expect(controller.pages, hasLength(8));
    expect(controller.currentPageIndex, equals(0));
    expect(controller.currentPage.id, equals(ColoringPageId.sun));
    expect(controller.selectedSwatchIndex, equals(0));
    expect(controller.selectedSwatch.accessibilityLabel, equals('Red Crayon'));
    expect(controller.selectedSwatch.isEraser, isFalse);
    expect(controller.hasAnyStrokesOnCurrentPage, isFalse);
  });

  test('every starter coloring page has distinct regions inside the paper sheet', () {
    for (final page in ColoringPageCatalog.pages) {
      expect(page.subjectRegions.length, greaterThanOrEqualTo(5), reason: page.id.name);
      final ids = page.regions.map((r) => r.id).toSet();
      expect(ids.length, equals(page.regions.length), reason: page.id.name);
      for (final region in page.regions) {
        final bounds = region.path.getBounds();
        expect(
          ColoringPageCatalog.paperRect.contains(bounds.topLeft),
          isTrue,
          reason: '${page.id.name}.${region.id} topLeft must lie within paperRect',
        );
        expect(
          ColoringPageCatalog.paperRect.contains(bounds.bottomRight),
          isTrue,
          reason: '${page.id.name}.${region.id} bottomRight must lie within paperRect',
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
    expect(stroke.pointCount, equals(3));
    expect(controller.regionCoverage('sunFace'), greaterThan(0));
    expect(controller.regionCoverage('leftCloud'), equals(0));
  });

  test('supports simultaneous multi-touch strokes without blocking or cancelling each other', () {
    const sunCenter = Offset(683, 360);
    const leftCloudCenter = Offset(418, 488);

    controller.handlePointerDown(10, leftCloudCenter);
    controller.handlePointerDown(11, sunCenter);
    expect(controller.hasActiveStroke, isTrue);

    controller.handlePointerMove(11, const Offset(710, 370));
    controller.handlePointerUp(10);
    // Pointer 11 continues cleanly after pointer 10 lifts.
    expect(controller.hasActiveStroke, isTrue);
    controller.handlePointerMove(11, const Offset(660, 340));
    controller.handlePointerUp(11);
    expect(controller.hasActiveStroke, isFalse);

    expect(controller.currentPageStrokes, hasLength(2));
    expect(
      controller.currentPageStrokes.map((s) => s.regionId),
      equals(['leftCloud', 'sunFace']),
    );
  });

  test('switching crayons plays crayonPick and applies the chosen color and eraser', () {
    final blueIndex = controller.palette.indexWhere((s) => s.id == 'blue');
    final eraserIndex = controller.palette.indexWhere((s) => s.isEraser);
    expect(blueIndex, greaterThan(0));
    expect(eraserIndex, greaterThan(0));

    controller.selectSwatch(blueIndex);
    expect(controller.selectedSwatch.id, equals('blue'));
    expect(audio.played.last.cue, equals(SoundCue.crayonPick));

    const sunCenter = Offset(683, 360);
    controller.handlePointerDown(1, sunCenter);
    controller.handlePointerUp(1);
    expect(controller.currentPageStrokes.last.color, equals(controller.palette[blueIndex].color));
    expect(controller.currentPageStrokes.last.isEraser, isFalse);
    final coverageBeforeErase = controller.regionCoverage('sunFace');
    expect(coverageBeforeErase, greaterThan(0));

    controller.selectSwatch(eraserIndex);
    controller.handlePointerDown(2, sunCenter);
    controller.handlePointerUp(2);
    expect(controller.currentPageStrokes.last.isEraser, isTrue);
    expect(controller.regionCoverage('sunFace'), lessThan(coverageBeforeErase));
  });

  test('page flipping wraps around all pages and preserves strokes per page', () {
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
  });

  test('clearCurrentPage clears only the active page and resets celebration state', () {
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
  });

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
          path: Path()..addOval(Rect.fromCircle(center: const Offset(450, 400), radius: 50)),
        ),
        ColoringRegion(
          id: 'rightCircle',
          path: Path()..addOval(Rect.fromCircle(center: const Offset(750, 400), radius: 50)),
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
}
