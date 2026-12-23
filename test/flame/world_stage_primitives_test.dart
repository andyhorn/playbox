import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';
import 'dart:ui' as ui show Image;

import 'package:flame/camera.dart';
import 'package:flame/components.dart';
import 'package:flame/effects.dart';
import 'package:flame/game.dart';
import 'package:flame/particles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/flame/padded_hitbox.dart';
import 'package:playbox/flame/sprite_loader.dart';
import 'package:playbox/flame/world_stage_primitives.dart';

import '../helpers/raster.dart';

class _PlainSpriteComponent extends PositionComponent
    with HasGameReference<FlameGame>, SpriteLoader, BundledSprite {
  _PlainSpriteComponent({required this.spriteAssetFile})
      : super(size: Vector2(120, 90));

  @override
  final String spriteAssetFile;

  bool sleeping = false;
  bool keepAspect = false;

  @override
  void render(Canvas canvas) {
    renderSpriteOrFallback(
      canvas,
      nightness: sleeping ? 1 : 0,
      keepAspect: keepAspect,
    );
  }
}

ui.Image _solidImage(int width, int height) {
  final recorder = PictureRecorder();
  Canvas(recorder).drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = const Color(0xFFFFFFFF),
  );
  final picture = recorder.endRecording();
  final image = picture.toImageSync(width, height);
  picture.dispose();
  return image;
}

int _litPixels(ByteData bytes) {
  var lit = 0;
  for (var i = 3; i < bytes.lengthInBytes; i += 4) {
    if (bytes.getUint8(i) > 0) lit++;
  }
  return lit;
}

AmbientSwayComponent _swayLayer({
  required double nightness,
  double swayRadians = 0.01,
  Offset pivot = const Offset(50, 90),
  double phase = 0,
  double? drawWidth,
}) {
  return AmbientSwayComponent(
    imageFile: 'block_pad.png',
    offset: const Offset(100, 200),
    nightness: () => nightness,
    tint: const Color(0xFF4A5A7A),
    period: 8,
    phase: phase,
    swayRadians: swayRadians,
    pivot: pivot,
    driftPixels: 12,
    drawWidth: drawWidth,
  );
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

  testWidgets('sprites keep their own proportions inside their box', (
    tester,
  ) async {
    final game = FlameGame();
    game.images
      ..add('wide.png', _solidImage(200, 50))
      ..add('tall.png', _solidImage(40, 180));
    final wide = _PlainSpriteComponent(spriteAssetFile: 'wide.png')
      ..keepAspect = true;
    final tall = _PlainSpriteComponent(spriteAssetFile: 'tall.png')
      ..keepAspect = true;
    final stretched = _PlainSpriteComponent(spriteAssetFile: 'wide.png');
    const box = Rect.fromLTWH(0, 0, 120, 90);

    expect(wide.fittedSpriteRect(box), equals(box));

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<FlameGame>(game: game)),
    );
    await tester.pump();
    await tester.runAsync(() async {
      await game.world.addAll([wide, tall, stretched]);
      await game.ready();
      await wide.ensureSpriteLoaded();
      await tall.ensureSpriteLoaded();
      await stretched.ensureSpriteLoaded();
    });

    expect(
      wide.fittedSpriteRect(box),
      equals(const Rect.fromLTWH(0, 60, 120, 30)),
    );
    expect(
      tall.fittedSpriteRect(box),
      equals(const Rect.fromLTWH(50, 0, 20, 90)),
    );
    expect(
      wide.fittedSpriteRect(const Rect.fromLTWH(10, 20, 120, 90)),
      equals(const Rect.fromLTWH(10, 80, 120, 30)),
    );

    Future<Rect> drawnBounds(PositionComponent component) async {
      final bytes = await tester.runAsync(
        () => rasterize(component.render, width: 120, height: 90),
      );
      return litBounds(bytes!, 120);
    }

    void expectRect(Rect actual, Rect expected) {
      expect(actual.left, closeTo(expected.left, 1));
      expect(actual.top, closeTo(expected.top, 1));
      expect(actual.right, closeTo(expected.right, 1));
      expect(actual.bottom, closeTo(expected.bottom, 1));
    }

    expectRect(await drawnBounds(wide), const Rect.fromLTWH(0, 60, 120, 30));
    expectRect(await drawnBounds(tall), const Rect.fromLTWH(50, 0, 20, 90));
    expectRect(await drawnBounds(stretched), box);

    final offsetPixels = await tester.runAsync(
      () => rasterize(
        (canvas) => wide.renderSpriteOrFallback(
          canvas,
          nightness: 0,
          position: Vector2(10, 20),
          renderSize: Vector2(60, 40),
          keepAspect: true,
        ),
        width: 120,
        height: 90,
      ),
    );
    expectRect(
      litBounds(offsetPixels!, 120),
      const Rect.fromLTWH(10, 45, 60, 15),
    );
  });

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

  test('NightSkyComponent defaults to visible when isVisible is omitted', () async {
    final nightSky = NightSkyComponent();
    final bytes = await rasterize(nightSky.render);
    expect(_litPixels(bytes), greaterThan(0));
  });

  test('NightSkyComponent scales star alpha by opacity and hides at 0', () async {
    var opacity = 0.5;
    final nightSky = NightSkyComponent(opacity: () => opacity);
    final star = nightSky.starCenters.first;
    final offset = (star.dy.round() * 1366 + star.dx.round()) * 4 + 3;

    final half = await rasterize(nightSky.render);
    expect(half.getUint8(offset), inInclusiveRange(125, 131));

    final moon = nightSky.moonCenterPixels;
    final moonX = (moon.dx - 22).round();
    final moonY = (moon.dy + 10).round();
    final moonOffset = (moonY * 1366 + moonX) * 4 + 3;
    expect(half.getUint8(moonOffset), inInclusiveRange(124, 132));

    opacity = 0;
    final none = await rasterize(nightSky.render);
    expect(_litPixels(none), equals(0));
  });

  test('NightSkyComponent scales its veil by opacity', () async {
    var opacity = 0.5;
    final nightSky = NightSkyComponent(
      opacity: () => opacity,
      veilColor: const Color(0x80000000),
    );
    const veilOnly = (1000 * 1366 + 100) * 4 + 3;

    final half = await rasterize(nightSky.render);
    expect(half.getUint8(veilOnly), inInclusiveRange(60, 68));

    opacity = 0;
    final none = await rasterize(nightSky.render);
    expect(_litPixels(none), equals(0));
  });

  test('NightSkyComponent resolves custom star and moon positions', () {
    final nightSky = NightSkyComponent(
      starPositions: const [Offset(0.5, 0.1), Offset(0.25, 0.2)],
      moonCenter: const Offset(0.55, 0.11),
    );

    expect(
      nightSky.starCenters,
      equals([const Offset(683, 102.4), const Offset(341.5, 204.8)]),
    );
    expect(nightSky.starRadii, equals([4.5, 3.0]));
    expect(nightSky.moonCenterPixels.dx, closeTo(751.3, 0.01));
    expect(nightSky.moonCenterPixels.dy, closeTo(112.64, 0.01));
    expect(nightSky.moonRadius, equals(38));
  });

  test('stageFractions normalises stage pixels', () {
    final fractions = stageFractions(const [
      (0.0, 0.0),
      (683.0, 512.0),
      (worldStageVirtualWidth, worldStageVirtualHeight),
    ]);

    expect(
      fractions,
      equals(const [Offset(0, 0), Offset(0.5, 0.5), Offset(1, 1)]),
    );
    expect(stageFractions(const []), isEmpty);
  });

  test('SleepAtmosphereComponent draws nothing at nightness 0', () async {
    final atmosphere = SleepAtmosphereComponent(
      nightness: () => 0,
      random: math.Random(7),
    );
    final bytes = await rasterize(atmosphere.render);
    expect(_litPixels(bytes), equals(0));
  });

  test('SleepAtmosphereComponent draws fireflies and starlight at nightness 1', () async {
    final atmosphere = SleepAtmosphereComponent(
      nightness: () => 1,
      random: math.Random(7),
    );
    final bytes = await rasterize(atmosphere.render);
    expect(_litPixels(bytes), greaterThan(100));
  });

  test('SleepAtmosphereComponent fireflies move across updates', () {
    final atmosphere = SleepAtmosphereComponent(
      nightness: () => 1,
      random: math.Random(7),
    );
    final before = atmosphere.fireflyPositions;
    atmosphere.update(2);
    final after = atmosphere.fireflyPositions;

    expect(after, hasLength(before.length));
    expect(after, isNot(equals(before)));
  });

  test('SleepAtmosphereComponent holds still while nightness is 0', () {
    final atmosphere = SleepAtmosphereComponent(
      nightness: () => 0,
      random: math.Random(7),
    );
    final before = atmosphere.fireflyPositions;
    atmosphere.update(2);

    expect(atmosphere.fireflyPositions, equals(before));
  });

  test('SleepAtmosphereComponent keeps starlight inside its region', () {
    const region = Rect.fromLTRB(12, 12, 948, 168);
    for (var seed = 0; seed < 20; seed++) {
      final atmosphere = SleepAtmosphereComponent(
        nightness: () => 1,
        random: math.Random(seed),
        starlightRegion: region,
      );
      final bounds = atmosphere.starlightBounds;
      expect(bounds, hasLength(6));
      for (final rect in bounds) {
        expect(rect.left, greaterThanOrEqualTo(region.left));
        expect(rect.top, greaterThanOrEqualTo(region.top));
        expect(rect.right, lessThanOrEqualTo(region.right));
        expect(rect.bottom, lessThanOrEqualTo(region.bottom));
      }
    }
  });

  test('SleepAtmosphereComponent defaults starlight to the upper 40% of the viewport', () {
    final atmosphere = SleepAtmosphereComponent(
      nightness: () => 1,
      random: math.Random(3),
    );
    for (final rect in atmosphere.starlightBounds) {
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(1024 * 0.4));
    }
  });

  test('ambient dust draws by day and not at night', () async {
    const region = Rect.fromLTRB(0, 600, 1366, 900);
    var night = 0.0;
    final dust = AmbientDustComponent(
      region: region,
      nightness: () => night,
      random: math.Random(7),
    );

    final day = await rasterize(dust.render);
    expect(_litPixels(day), greaterThan(100));
    var brightest = 0;
    for (var i = 3; i < day.lengthInBytes; i += 4) {
      brightest = math.max(brightest, day.getUint8(i));
    }
    const glintAlphaCap = 0.6 * 255;
    expect(brightest, lessThanOrEqualTo(glintAlphaCap.ceil()));

    night = 1;
    expect(_litPixels(await rasterize(dust.render)), equals(0));
  });

  test('ambient dust drifts inside its region by day and holds still at night', () {
    const region = Rect.fromLTRB(0, 600, 1366, 900);
    var night = 0.0;
    final dust = AmbientDustComponent(
      region: region,
      nightness: () => night,
      random: math.Random(7),
    );
    final start = dust.motePositions;
    expect(start, hasLength(10));
    expect(dust.glintBounds, hasLength(4));
    for (final glint in dust.glintBounds) {
      expect(region.contains(glint.topLeft), isTrue);
      expect(region.contains(glint.bottomRight), isTrue);
    }

    for (var i = 0; i < 60; i++) {
      dust.update(0.5);
      for (final mote in dust.motePositions) {
        expect(region.contains(mote), isTrue, reason: '$mote left the yard');
      }
    }
    final drifted = dust.motePositions;
    expect(drifted, isNot(equals(start)));

    night = 1;
    dust.update(2);
    expect(dust.motePositions, equals(drifted));
  });

  test('createFloatingStarParticles builds count stars that rise over time', () {
    final system = createFloatingStarParticles(
      origin: const Offset(300, 400),
      count: 5,
      random: math.Random(4),
    );
    expect(system, isA<FloatingStarParticles>());
    expect(system.position, equals(Vector2(300, 400)));

    final composed = system.particle! as ComposedParticle;
    expect(composed.children, hasLength(5));

    final star = composed.children.first as MovingParticle;
    expect(star.lifespan, equals(1.8));
  });

  test('AmbientSwayComponent sits at its offset', () {
    expect(_swayLayer(nightness: 0).position, equals(Vector2(100, 200)));
  });

  test('AmbientSwayComponent sways fully by day a quarter period in', () {
    final layer = _swayLayer(nightness: 0)..update(2);

    expect(layer.swayAngle, closeTo(0.01, 1e-9));
    expect(layer.drift, closeTo(12, 1e-9));
  });

  test('AmbientSwayComponent holds still at nightness 1', () {
    final layer = _swayLayer(nightness: 1)..update(2);

    expect(layer.swayAngle, equals(0));
    expect(layer.drift, equals(0));
  });

  test('AmbientSwayComponent halves its sway at nightness 0.5', () {
    final layer = _swayLayer(nightness: 0.5)..update(2);

    expect(layer.drift, closeTo(6, 1e-9));
  });

  test('AmbientSwayComponent clamps nightness outside 0-1', () {
    expect((_swayLayer(nightness: 2)..update(2)).drift, equals(0));
    expect((_swayLayer(nightness: -1)..update(2)).drift, closeTo(12, 1e-9));
  });

  test('AmbientSwayComponent starts its cycle at phase', () {
    final layer = _swayLayer(nightness: 0, phase: math.pi / 2);

    expect(layer.drift, closeTo(12, 1e-9));
    expect(layer.swayAngle, closeTo(0.01, 1e-9));
  });

  test('AmbientSwayComponent tints its paint by nightness', () {
    expect(_swayLayer(nightness: 0).paint.colorFilter, isNull);
    expect(
      _swayLayer(nightness: 1).paint.colorFilter,
      equals(const ColorFilter.mode(Color(0xFF4A5A7A), BlendMode.modulate)),
    );
  });

  testWidgets('AmbientSwayComponent draws nothing until its image loads', (
    tester,
  ) async {
    final layer = _swayLayer(nightness: 0);

    final bytes = await tester.runAsync(
      () => rasterize(layer.render, width: 400, height: 200),
    );

    expect(layer.hasSprite, isFalse);
    expect(_litPixels(bytes!), equals(0));
  });

  testWidgets('AmbientSwayComponent draws its image shifted by the drift', (
    tester,
  ) async {
    final day = _swayLayer(nightness: 0, swayRadians: 0);
    final night = _swayLayer(nightness: 1, swayRadians: 0);
    final game = FlameGame();

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<FlameGame>(game: game)),
    );
    await tester.pump();
    await tester.runAsync(() async {
      await game.world.addAll([day, night]);
      await game.ready();
      await day.ensureSpriteLoaded();
      await night.ensureSpriteLoaded();
    });
    day.update(2);
    night.update(2);

    const width = 400;
    final dayBytes = await tester.runAsync(
      () => rasterize(day.render, width: width, height: 200),
    );
    final nightBytes = await tester.runAsync(
      () => rasterize(night.render, width: width, height: 200),
    );

    expect(day.hasSprite, isTrue);
    expect(_litPixels(nightBytes!), greaterThan(0));
    expect(
      litBounds(dayBytes!, width).left - litBounds(nightBytes, width).left,
      equals(12),
    );
  });

  Future<void> expectRocksAboutPivot(
    WidgetTester tester, {
    required Offset pivot,
    double? drawWidth,
  }) async {
    AmbientSwayComponent layer(double nightness) => _swayLayer(
      drawWidth: drawWidth,
      nightness: nightness,
      swayRadians: math.pi / 2,
      pivot: pivot,
    );
    final day = layer(0);
    final night = layer(1);
    final game = FlameGame();

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<FlameGame>(game: game)),
    );
    await tester.pump();
    await tester.runAsync(() async {
      await game.world.addAll([day, night]);
      await game.ready();
      await day.ensureSpriteLoaded();
      await night.ensureSpriteLoaded();
    });
    day.update(2);
    night.update(2);

    const size = 600;
    void Function(Canvas) centred(AmbientSwayComponent layer) => (canvas) {
      canvas.translate(200, 200);
      layer.render(canvas);
    };
    final dayBytes = await tester.runAsync(
      () => rasterize(centred(day), width: size, height: size),
    );
    final nightBytes = await tester.runAsync(
      () => rasterize(centred(night), width: size, height: size),
    );
    const origin = Offset(200, 200);
    final upright = litBounds(nightBytes!, size);
    final rocked = litBounds(dayBytes!, size);
    final fromPivot = upright.center - origin - pivot;
    final quarterTurn = Offset(-fromPivot.dy, fromPivot.dx);
    final expectedCentre = origin + pivot + quarterTurn + const Offset(12, 0);

    expect(rocked.width, closeTo(upright.height, 2));
    expect(rocked.height, closeTo(upright.width, 2));
    expect((rocked.center - expectedCentre).distance, lessThan(3));
  }

  testWidgets('AmbientSwayComponent rocks its image about the pivot', (
    tester,
  ) async {
    await expectRocksAboutPivot(tester, pivot: const Offset(153, 58));
  });

  testWidgets('AmbientSwayComponent rocks a scaled image about the pivot', (
    tester,
  ) async {
    await expectRocksAboutPivot(
      tester,
      pivot: const Offset(60, 46),
      drawWidth: 120,
    );
  });

  testWidgets('AmbientSwayComponent draws at drawWidth', (tester) async {
    final layer = _swayLayer(nightness: 1, drawWidth: 100);
    final game = FlameGame();

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<FlameGame>(game: game)),
    );
    await tester.pump();
    await tester.runAsync(() async {
      await game.world.add(layer);
      await game.ready();
      await layer.ensureSpriteLoaded();
    });

    final bytes = await tester.runAsync(
      () => rasterize(layer.render, width: 400, height: 200),
    );
    final drawn = litBounds(bytes!, 400);
    final image = layer.sprite!.srcSize;

    expect(drawn.width, closeTo(100, 2));
    expect(drawn.height, closeTo(100 * image.y / image.x, 2));
  });

  group('floating star rendering', () {
    const width = 400;
    const height = 500;
    const lifespan = 1.8;

    Future<ByteData> frameAt(double share) {
      final system = createFloatingStarParticles(
        origin: Offset.zero,
        count: 1,
        random: math.Random(4),
      );
      system.update(lifespan * share);
      return rasterize(
        (canvas) {
          canvas.translate(200, 450);
          system.render(canvas);
        },
        width: width,
        height: height,
      );
    }

    double centroidY(ByteData bytes) {
      var sum = 0;
      var lit = 0;
      for (var i = 3; i < bytes.lengthInBytes; i += 4) {
        if (bytes.getUint8(i) > 0) {
          sum += (i ~/ 4) ~/ width;
          lit++;
        }
      }
      return sum / lit;
    }

    test('draws lit pixels mid-life', () async {
      expect(_litPixels(await frameAt(0.5)), greaterThan(0));
    });

    test('rises between early and late life', () async {
      final early = centroidY(await frameAt(0.1));
      final late = centroidY(await frameAt(0.8));

      expect(late, lessThan(early));
    });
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

  testWidgets('addCappedParticle caps concurrent particle systems on a root', (
    tester,
  ) async {
    final game = FlameGame();
    await tester.pumpWidget(GameWidget<FlameGame>(game: game));
    await tester.pump();
    await tester.runAsync(() => game.ready());

    for (var i = 0; i < 6; i++) {
      addCappedParticle(
        game.world,
        createBurstParticles(
          origin: Offset(i * 10, 10),
          color: const Color(0xFFFFFFFF),
          count: 2,
          lifespan: 2.0,
        ),
        maxActive: 4,
      );
      await tester.pump(const Duration(milliseconds: 16));
    }

    expect(
      game.world.children.whereType<ParticleSystemComponent>(),
      hasLength(4),
    );
  });

  testWidgets('addCappedParticle caps bursts queued in the same frame', (
    tester,
  ) async {
    final game = FlameGame();
    await tester.pumpWidget(GameWidget<FlameGame>(game: game));
    await tester.pump();
    await tester.runAsync(() => game.ready());

    // Queue 6 bursts synchronously before Flame mounts any of them.
    for (var i = 0; i < 6; i++) {
      addCappedParticle(
        game.world,
        createBurstParticles(
          origin: Offset(i * 10, 10),
          color: const Color(0xFFFFFFFF),
          count: 2,
          lifespan: 0.2,
        ),
        maxActive: 4,
      );
    }

    await tester.pump(const Duration(milliseconds: 16));
    expect(
      game.world.children.whereType<ParticleSystemComponent>(),
      hasLength(4),
    );

    // Wait past lifespan so pending/mounted bursts clear, then confirm new
    // bursts are accepted again.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 16));
    expect(game.world.children.whereType<ParticleSystemComponent>(), isEmpty);

    addCappedParticle(
      game.world,
      createBurstParticles(
        origin: const Offset(20, 20),
        color: const Color(0xFFFFFFFF),
        count: 2,
        lifespan: 1.0,
      ),
      maxActive: 4,
    );
    await tester.pump(const Duration(milliseconds: 16));
    expect(
      game.world.children.whereType<ParticleSystemComponent>(),
      hasLength(1),
    );
  });
}
