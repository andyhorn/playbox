import 'dart:async';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:playbox/worlds/world_assets.dart';

/// Loads one bundled image into a [Sprite] and caches it on the component.
mixin SpriteLoader on PositionComponent, HasGameReference<FlameGame> {
  Sprite? _sprite;
  Future<void>? _spriteLoadFuture;

  /// Filename relative to [WorldAssets.imagePrefix].
  String get spriteAssetFile;

  /// The decoded sprite, or null until it has loaded.
  Sprite? get sprite => _sprite;

  /// Whether the bundled image has finished decoding.
  bool get hasSprite => _sprite != null;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    unawaited(ensureSpriteLoaded());
  }

  /// Ensures the bundled image is decoded and cached on this component.
  Future<void> ensureSpriteLoaded() {
    return _spriteLoadFuture ??= _loadSprite();
  }

  Future<void> _loadSprite() async {
    final image = await game.images.load(spriteAssetFile);
    if (!isRemoved) {
      _sprite = Sprite(image);
    }
  }
}
