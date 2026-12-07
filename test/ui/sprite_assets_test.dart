import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/flame/fire_station_game.dart';
import 'package:playbox/flame/hotspot_component.dart';
import 'package:playbox/flame/playbox_world_game.dart';
import 'package:playbox/flame/toy_component.dart';
import 'package:playbox/ports/audio_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/ui/playbox_app.dart';
import 'package:playbox/worlds/world_assets.dart';
import 'package:playbox/worlds/world_definition.dart';

class _TestClock implements Clock {
  @override
  DateTime now() => DateTime(2026, 12, 6, 10, 0);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every v1 Home Hub, Toy, and Hotspot asset resolves as a valid PNG', () async {
    for (final path in WorldAssets.allImageAssetPaths) {
      final data = await rootBundle.load(path);
      final bytes = data.buffer.asUint8List();
      expect(bytes.length, greaterThan(64), reason: '$path should be non-empty');
      expect(
        bytes.sublist(0, 8),
        equals(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
        reason: '$path must have a valid PNG signature',
      );
    }
  });

  testWidgets('Home Hub cards render bundled 2D artwork images', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      PlayboxApp(
        audio: const SilentAudioPort(),
        clock: _TestClock(),
        settings: InMemorySettingsStore(),
      ),
    );
    await tester.pump();

    expect(find.byType(Image), findsNWidgets(WorldRegistry.v1Worlds.length));
  });

  testWidgets('Fire Station and Dig Site load 2D sprites for all Toys and Hotspots', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1366, 1024));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final label in ['Fire Station', 'Dig Site']) {
      await tester.pumpWidget(
        PlayboxApp(
          key: ValueKey(label),
          audio: const SilentAudioPort(),
          clock: _TestClock(),
          settings: InMemorySettingsStore(),
        ),
      );
      await tester.pump();
      await tester.tap(find.bySemanticsLabel(label));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));

      if (label == 'Fire Station') {
        final game = tester
            .widget<GameWidget<FireStationGame>>(
              find.byType(GameWidget<FireStationGame>),
            )
            .game!;
        await tester.runAsync(() => game.preloadSprites());
        await tester.pump();

        final trucks =
            game.world.children.whereType<FireTruckComponent>().toList();
        final fireSlots =
            game.world.children.whereType<FireSlotComponent>().toList();
        expect(trucks, hasLength(1));
        expect(fireSlots, hasLength(6));
        expect(trucks.single.hasSprite, isTrue);
        for (final slot in fireSlots) {
          expect(
            slot.hasSprite,
            isTrue,
            reason: 'fire slot ${slot.slotIndex} should load sprite',
          );
        }
        continue;
      }

      final game = tester
          .widget<GameWidget<PlayboxWorldGame>>(
            find.byType(GameWidget<PlayboxWorldGame>),
          )
          .game!;
      await tester.runAsync(() => game.preloadSprites());
      await tester.pump();

      final toys = game.world.children.whereType<ToyComponent>().toList();
      final hotspots =
          game.world.children.whereType<HotspotComponent>().toList();
      expect(toys, isNotEmpty);
      expect(hotspots, isNotEmpty);

      for (final toy in toys) {
        expect(toy.hasSprite, isTrue, reason: '${toy.toyId} should load sprite');
      }
      for (final hotspot in hotspots) {
        expect(
          hotspot.hasSprite,
          isTrue,
          reason: '${hotspot.hotspotId} should load sprite',
        );
      }
    }
  });
}
