import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:playbox/controllers/world_controller.dart';
import 'package:playbox/ports/settings_store.dart';
import 'package:playbox/worlds/world_definition.dart';

void main() {
  test('WorldController exposes World definition and virtual landscape viewport', () {
    final definition = WorldRegistry.byId(WorldId.fireStation);
    final settings = InMemorySettingsStore();
    final controller = WorldController(
      definition: definition,
      settings: settings,
    );

    expect(controller.definition.id, equals(WorldId.fireStation));
    expect(controller.viewportSize, equals(const Size(1366, 1024)));
    expect(
      controller.bounds,
      equals(const Rect.fromLTWH(0, 0, 1366, 1024)),
    );
  });

  test('InMemorySettingsStore persists typed key-value entries', () {
    final store = InMemorySettingsStore();

    expect(store.getDouble('volume'), isNull);
    expect(store.getBool('flag'), isNull);
    expect(store.getInt('count'), isNull);
    expect(store.getString('label'), isNull);

    store.setDouble('volume', 0.75);
    store.setBool('flag', true);
    store.setInt('count', 123456789);
    store.setString('label', '2026-12-06');

    expect(store.getDouble('volume'), equals(0.75));
    expect(store.getBool('flag'), isTrue);
    expect(store.getInt('count'), equals(123456789));
    expect(store.getString('label'), equals('2026-12-06'));
  });
}
