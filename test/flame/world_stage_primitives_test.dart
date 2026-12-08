import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/camera.dart';
import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/world_stage_primitives.dart';

class _PlainSpriteComponent extends PositionComponent
    with HasGameReference<FlameGame>, BundledSprite {
  _PlainSpriteComponent({required this.spriteAssetFile})
      : super(size: Vector2(120, 90));

  @override
  final String spriteAssetFile;

  bool sleeping = false;

  @override
  void render(Canvas canvas) {
    renderSpriteOrFallback(canvas, sleeping: sleeping);
  }
}

void main() {
  testWidgets(
    'BundledSprite loads and renders inside a plain FlameGame',
    (tester) async {
      final spriteComponent = _PlainSpriteComponent(
        spriteAssetFile: 'fire_truck.png',
      );
      final game = FlameGame();

      await tester.pumpWidget(
        MaterialApp(
          home: GameWidget<FlameGame>(game: game),
        ),
      );
      await tester.pump();

      await tester.runAsync(() async {
        await game.world.add(spriteComponent);
        await game.ready();
        await spriteComponent.ensureSpriteLoaded();
      });
      await tester.pump();

      expect(spriteComponent.hasSprite, isTrue);

      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      spriteComponent.sleeping = false;
      spriteComponent.render(canvas);
      spriteComponent.sleeping = true;
      spriteComponent.render(canvas);
      recorder.endRecording().dispose();
    },
  );

  test('exports canonical 1366x1024 virtual stage constants and night sky color', () {
    expect(worldStageVirtualWidth, equals(1366.0));
    expect(worldStageVirtualHeight, equals(1024.0));
    expect(worldStageVirtualSize, equals(const Size(1366.0, 1024.0)));
    expect(nightSkyColor, equals(const Color(0xFF0D1B2A)));
  });

  test('dimGroundForWindDown darkens ground colors into the Wind-Down lightness band', () {
    const digSiteGround = Color(0xFFD7A86E);
    const fireStationGround = Color(0xFF8D99AE);
    const nearBlack = Color(0xFF050505);
    const pureWhite = Color(0xFFFFFFFF);

    final dimmedDigSite = dimGroundForWindDown(digSiteGround);
    final dimmedFireStation = dimGroundForWindDown(fireStationGround);
    final dimmedDark = dimGroundForWindDown(nearBlack);
    final dimmedLight = dimGroundForWindDown(pureWhite);

    final baseDigHsl = HSLColor.fromColor(digSiteGround);
    final dimmedDigHsl = HSLColor.fromColor(dimmedDigSite);
    expect(dimmedDigHsl.lightness, lessThan(baseDigHsl.lightness));
    expect(dimmedDigHsl.lightness, inInclusiveRange(0.08, 0.35));
    expect(dimmedDigHsl.hue, closeTo(baseDigHsl.hue, 1.5));

    final dimmedFireHsl = HSLColor.fromColor(dimmedFireStation);
    expect(dimmedFireHsl.lightness, inInclusiveRange(0.08, 0.35));

    expect(
      HSLColor.fromColor(dimmedDark).lightness,
      closeTo(0.08, 0.02),
    );
    expect(
      HSLColor.fromColor(dimmedLight).lightness,
      closeTo(0.35, 0.02),
    );
  });

  test('createWorldStageCamera configures top-left anchored 1366x1024 fixed resolution', () {
    final camera = createWorldStageCamera();
    expect(camera.viewfinder.anchor, equals(Anchor.topLeft));
    expect(camera.viewport, isA<FixedResolutionViewport>());
    final viewport = camera.viewport as FixedResolutionViewport;
    expect(viewport.resolution, equals(Vector2(1366.0, 1024.0)));
  });

  testWidgets('fromWorldStageOffset round-trips toWorldStageOffset', (
    tester,
  ) async {
    const widgetSizes = [Size(1366, 1024), Size(1194, 834), Size(667, 375)];
    const virtualPoints = [
      Offset(0, 0),
      Offset(683, 220),
      Offset(683, 640),
      Offset(343, 640),
      Offset(1023, 640),
      Offset(683, 900),
      Offset(1366, 1024),
    ];

    for (final widgetSize in widgetSizes) {
      tester.view.physicalSize = widgetSize;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final game = FlameGame(camera: createWorldStageCamera());
      await tester.pumpWidget(GameWidget<FlameGame>(game: game));
      await tester.pump();
      await tester.runAsync(() => game.ready());

      for (final point in virtualPoints) {
        final widgetPoint = fromWorldStageOffset(widgetSize, point);
        final roundTrip = toWorldStageOffset(game.camera, widgetPoint);
        expect(
          (roundTrip - point).distance,
          lessThanOrEqualTo(0.5),
          reason: '$point on $widgetSize came back as $roundTrip',
        );
      }

      final viewport = game.camera.viewport as FixedResolutionViewport;
      expect(
        worldStageScale(widgetSize),
        closeTo(viewport.scale.x, 1e-9),
        reason: 'scale on $widgetSize',
      );
    }
  });

  test('NightSkyComponent draws stars and crescent moon only when visible', () async {
    var visible = false;
    final nightSky = NightSkyComponent(isVisible: () => visible);

    Future<int> sampleAlphaAt(int x, int y) async {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      nightSky.render(canvas);
      final picture = recorder.endRecording();
      final image = picture.toImageSync(1366, 1024);
      final byteData = await image.toByteData(format: ImageByteFormat.rawRgba);
      image.dispose();
      picture.dispose();
      final offset = (y * 1366 + x) * 4;
      return byteData!.getUint8(offset + 3);
    }

    final starX = (1366 * 0.12).round();
    final starY = (1024 * 0.14).round();
    final moonLitX = (1366 * 0.82 - 22).round();
    final moonLitY = (1024 * 0.22 + 10).round();

    expect(await sampleAlphaAt(starX, starY), equals(0));
    expect(await sampleAlphaAt(moonLitX, moonLitY), equals(0));

    visible = true;
    expect(await sampleAlphaAt(starX, starY), equals(255));
    expect(await sampleAlphaAt(moonLitX, moonLitY), equals(255));
  });

  testWidgets(
    'shared particle helpers mount at expected origins and complete after their lifespans',
    (tester) async {
      final game = FlameGame();
      await tester.pumpWidget(
        MaterialApp(
          home: GameWidget<FlameGame>(game: game),
        ),
      );
      await tester.pump();
      await tester.runAsync(() => game.ready());

      final burst = createBurstParticles(
        origin: const Offset(300, 400),
        color: const Color(0xFFFFEB3B),
        count: 10,
        random: math.Random(1),
      );
      final stream = createStreamParticles(
        origin: const Offset(200, 700),
        target: const Offset(800, 450),
        color: const Color(0xFF29B6F6),
        random: math.Random(2),
      );
      final rising = createRisingParticles(
        origin: const Offset(500, 500),
        color: const Color(0xFFE1F5FE),
        count: 4,
      );
      final sleepyZzz = createSleepyZzzParticles(
        origin: const Offset(600, 650),
      );

      expect(burst.position, equals(Vector2(300, 400)));
      expect(stream.position, equals(Vector2(200, 700)));
      expect(rising.position, equals(Vector2(500, 500)));
      expect(sleepyZzz.position, equals(Vector2(600, 610)));

      await tester.runAsync(() async {
        await game.world.addAll([burst, stream, rising, sleepyZzz]);
        await game.ready();
      });

      expect(
        game.world.children.whereType<ParticleSystemComponent>().length,
        equals(4),
      );

      game.update(0.30);
      game.world.children.whereType<ParticleSystemComponent>().forEach((c) {
        final recorder = PictureRecorder();
        c.render(Canvas(recorder));
        recorder.endRecording().dispose();
      });
      expect(stream.isMounted, isTrue);
      expect(burst.isMounted, isTrue);
      expect(rising.isMounted, isTrue);
      expect(sleepyZzz.isMounted, isTrue);

      game.update(0.30);
      game.update(0.01);
      expect(stream.isMounted, isFalse);
      expect(burst.isMounted, isTrue);

      game.update(0.10);
      game.update(0.01);
      expect(burst.isMounted, isFalse);
      expect(rising.isMounted, isTrue);
      expect(sleepyZzz.isMounted, isTrue);

      game.update(0.40);
      game.update(0.01);
      expect(rising.isMounted, isFalse);
      expect(sleepyZzz.isMounted, isFalse);
    },
  );

  testWidgets(
    'playBounceEffect replaces running ScaleEffect and resets component scale',
    (tester) async {
      final game = FlameGame();
      final target = PositionComponent(size: Vector2(100, 80));

      await tester.pumpWidget(
        MaterialApp(
          home: GameWidget<FlameGame>(game: game),
        ),
      );
      await tester.pump();
      await tester.runAsync(() async {
        await game.world.add(target);
        await game.ready();
      });

      playBounceEffect(target);
      game.update(0.05);
      final first = target.children.whereType<ScaleEffect>().single;
      expect(target.scale, isNot(equals(Vector2.all(1))));

      playBounceEffect(
        target,
        targetScale: Vector2(1.12, 0.9),
        duration: 0.12,
        reverseDuration: 0.14,
      );
      expect(target.scale, equals(Vector2.all(1)));
      game.update(0.01);
      final second = target.children.whereType<ScaleEffect>().single;
      expect(second, isNot(same(first)));
    },
  );

  test('renderSleepCue draws a visible Wind-Down Z glyph', () async {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    renderSleepCue(canvas, centerX: 50, top: 30);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(100, 60);
    final byteData = await image.toByteData(format: ImageByteFormat.rawRgba);
    image.dispose();
    picture.dispose();

    var litPixels = 0;
    for (var i = 3; i < byteData!.lengthInBytes; i += 4) {
      if (byteData.getUint8(i) > 0) {
        litPixels++;
      }
    }
    expect(litPixels, greaterThan(20));
  });
}
