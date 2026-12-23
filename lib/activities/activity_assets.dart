/// Canonical bundled 2D sprite asset catalog for Letters & Numbers Activities.
///
/// Mirrors [WorldAssets] for Letter Find (26 US-phonics anchor icons),
/// Count Play (6 rotating props, 3 open-top Drop Zones, golden star FX),
/// and the Count Play Home Hub illustration.
library;

/// A single Letter Find US-phonics anchor entry (`A`–`Z`).
final class LetterAnchor {
  const LetterAnchor({
    required this.letter,
    required this.phonicsLabel,
    required this.anchorWord,
    required this.spriteFile,
  });

  /// Canonical uppercase letter (`A`–`Z`).
  final String letter;

  /// US-phonics IPA label (e.g. `'/æ/'`, `'/ks/'`).
  final String phonicsLabel;

  /// Anchor word spoken in reinforcement (e.g. `'Apple'`, `'Fox'`).
  final String anchorWord;

  /// Filename relative to [ActivityAssets.imagePrefix] (matching Flame's image
  /// cache prefix).
  final String spriteFile;

  /// Full Flutter asset path under `assets/images/`.
  String get assetPath => ActivityAssets.imageAssetPath(spriteFile);
}

/// The 6 rotating toddler-friendly props used in Count Play.
enum CountPlayProp {
  trafficCone('Traffic Cone', 'traffic_cone.png'),
  fireHydrant('Fire Hydrant', 'fire_hydrant.png'),
  tabbyCat('Tabby Cat', 'tabby_cat.png'),
  miniFireTruck('Mini Fire Truck', 'fire_truck.png'),
  apple('Apple', 'activities/anchors/anchor_a_apple.png'),
  woodenBlock('Wooden Block', 'activities/count_play/prop_wooden_block.png');

  const CountPlayProp(this.label, this.spriteFile);

  /// Human-readable prop name.
  final String label;

  /// Filename relative to [ActivityAssets.imagePrefix].
  final String spriteFile;

  /// Full Flutter asset path under `assets/images/`.
  String get assetPath => ActivityAssets.imageAssetPath(spriteFile);
}

/// The 3 open-top Drop Zone containers used in Count Play.
enum CountPlayDropZone {
  dumpTruckBed(
    'Dump Truck Bed',
    'activities/count_play/drop_zone_dump_truck_bed.png',
  ),
  toyCrate(
    'Toy Crate',
    'activities/count_play/drop_zone_toy_crate.png',
  ),
  wovenBasket(
    'Woven Basket',
    'activities/count_play/drop_zone_woven_basket.png',
  );

  const CountPlayDropZone(this.label, this.spriteFile);

  /// Human-readable Drop Zone name.
  final String label;

  /// Filename relative to [ActivityAssets.imagePrefix].
  final String spriteFile;

  /// Full Flutter asset path under `assets/images/`.
  String get assetPath => ActivityAssets.imageAssetPath(spriteFile);
}

/// Canonical bundled 2D sprite asset paths for Letters & Numbers Activities.
abstract final class ActivityAssets {
  /// Directory prefix matching Flame's default image cache prefix.
  static const String imagePrefix = 'assets/images/';

  /// Filename relative to [imagePrefix] for the Count Play Wooden Block prop.
  static const String propWoodenBlockSprite =
      'activities/count_play/prop_wooden_block.png';

  /// Filename relative to [imagePrefix] for the Count Play Golden Star FX.
  static const String fxStarSprite = 'activities/count_play/fx_star.png';

  /// Flutter asset path for the Count Play Golden Star FX.
  static const String fxStarAsset = '$imagePrefix$fxStarSprite';

  /// Flutter asset path for the Count Play Home Hub illustration.
  static const String homeCountPlayAsset = '${imagePrefix}home_count_play.png';

  /// Flutter asset path for the Coloring Home Hub illustration.
  static const String homeColoringAsset = '${imagePrefix}home_coloring.png';

  /// Full Flutter asset path for a sprite filename relative to [imagePrefix].
  static String imageAssetPath(String spriteFile) => '$imagePrefix$spriteFile';

  /// Complete 26-item US-phonics anchor catalog (`A`–`Z`).
  ///
  /// Reuses v1 World sprites for `C` (`tabby_cat.png`) and `F` (`fire_truck.png`).
  static const List<LetterAnchor> letterAnchors = [
    LetterAnchor(
      letter: 'A',
      phonicsLabel: '/æ/',
      anchorWord: 'Apple',
      spriteFile: 'activities/anchors/anchor_a_apple.png',
    ),
    LetterAnchor(
      letter: 'B',
      phonicsLabel: '/b/',
      anchorWord: 'Bus',
      spriteFile: 'activities/anchors/anchor_b_bus.png',
    ),
    LetterAnchor(
      letter: 'C',
      phonicsLabel: '/k/',
      anchorWord: 'Cat',
      spriteFile: 'tabby_cat.png',
    ),
    LetterAnchor(
      letter: 'D',
      phonicsLabel: '/d/',
      anchorWord: 'Duck',
      spriteFile: 'activities/anchors/anchor_d_duck.png',
    ),
    LetterAnchor(
      letter: 'E',
      phonicsLabel: '/ɛ/',
      anchorWord: 'Egg',
      spriteFile: 'activities/anchors/anchor_e_egg.png',
    ),
    LetterAnchor(
      letter: 'F',
      phonicsLabel: '/f/',
      anchorWord: 'Fire truck',
      spriteFile: 'fire_truck.png',
    ),
    LetterAnchor(
      letter: 'G',
      phonicsLabel: '/g/',
      anchorWord: 'Goat',
      spriteFile: 'activities/anchors/anchor_g_goat.png',
    ),
    LetterAnchor(
      letter: 'H',
      phonicsLabel: '/h/',
      anchorWord: 'Hat',
      spriteFile: 'activities/anchors/anchor_h_hat.png',
    ),
    LetterAnchor(
      letter: 'I',
      phonicsLabel: '/ɪ/',
      anchorWord: 'Igloo',
      spriteFile: 'activities/anchors/anchor_i_igloo.png',
    ),
    LetterAnchor(
      letter: 'J',
      phonicsLabel: '/dʒ/',
      anchorWord: 'Jet',
      spriteFile: 'activities/anchors/anchor_j_jet.png',
    ),
    LetterAnchor(
      letter: 'K',
      phonicsLabel: '/k/',
      anchorWord: 'Kite',
      spriteFile: 'activities/anchors/anchor_k_kite.png',
    ),
    LetterAnchor(
      letter: 'L',
      phonicsLabel: '/l/',
      anchorWord: 'Lion',
      spriteFile: 'activities/anchors/anchor_l_lion.png',
    ),
    LetterAnchor(
      letter: 'M',
      phonicsLabel: '/m/',
      anchorWord: 'Moon',
      spriteFile: 'activities/anchors/anchor_m_moon.png',
    ),
    LetterAnchor(
      letter: 'N',
      phonicsLabel: '/n/',
      anchorWord: 'Nest',
      spriteFile: 'activities/anchors/anchor_n_nest.png',
    ),
    LetterAnchor(
      letter: 'O',
      phonicsLabel: '/ɑ/',
      anchorWord: 'Octopus',
      spriteFile: 'activities/anchors/anchor_o_octopus.png',
    ),
    LetterAnchor(
      letter: 'P',
      phonicsLabel: '/p/',
      anchorWord: 'Pig',
      spriteFile: 'activities/anchors/anchor_p_pig.png',
    ),
    LetterAnchor(
      letter: 'Q',
      phonicsLabel: '/kw/',
      anchorWord: 'Queen',
      spriteFile: 'activities/anchors/anchor_q_queen.png',
    ),
    LetterAnchor(
      letter: 'R',
      phonicsLabel: '/ɹ/',
      anchorWord: 'Rocket',
      spriteFile: 'activities/anchors/anchor_r_rocket.png',
    ),
    LetterAnchor(
      letter: 'S',
      phonicsLabel: '/s/',
      anchorWord: 'Sun',
      spriteFile: 'activities/anchors/anchor_s_sun.png',
    ),
    LetterAnchor(
      letter: 'T',
      phonicsLabel: '/t/',
      anchorWord: 'Turtle',
      spriteFile: 'activities/anchors/anchor_t_turtle.png',
    ),
    LetterAnchor(
      letter: 'U',
      phonicsLabel: '/ʌ/',
      anchorWord: 'Umbrella',
      spriteFile: 'activities/anchors/anchor_u_umbrella.png',
    ),
    LetterAnchor(
      letter: 'V',
      phonicsLabel: '/v/',
      anchorWord: 'Van',
      spriteFile: 'activities/anchors/anchor_v_van.png',
    ),
    LetterAnchor(
      letter: 'W',
      phonicsLabel: '/w/',
      anchorWord: 'Wagon',
      spriteFile: 'activities/anchors/anchor_w_wagon.png',
    ),
    LetterAnchor(
      letter: 'X',
      phonicsLabel: '/ks/',
      anchorWord: 'Fox',
      spriteFile: 'activities/anchors/anchor_x_fox.png',
    ),
    LetterAnchor(
      letter: 'Y',
      phonicsLabel: '/j/',
      anchorWord: 'Yo-yo',
      spriteFile: 'activities/anchors/anchor_y_yoyo.png',
    ),
    LetterAnchor(
      letter: 'Z',
      phonicsLabel: '/z/',
      anchorWord: 'Zebra',
      spriteFile: 'activities/anchors/anchor_z_zebra.png',
    ),
  ];

  static final Map<String, LetterAnchor> _anchorsByLetter = {
    for (final anchor in letterAnchors) anchor.letter: anchor,
  };

  /// Resolves the [LetterAnchor] for a single `A`–`Z` letter (case-insensitive).
  static LetterAnchor anchorForLetter(String letter) {
    final normalized = letter.toUpperCase();
    final anchor = _anchorsByLetter[normalized];
    if (anchor == null) {
      throw ArgumentError.value(letter, 'letter', 'Must be a single A-Z letter');
    }
    return anchor;
  }

  /// Curated thematic pairings between each Count Play Drop Zone and its
  /// matching props.
  static const Map<CountPlayDropZone, List<CountPlayProp>>
      curatedDropZonePairings = {
    CountPlayDropZone.dumpTruckBed: [
      CountPlayProp.trafficCone,
      CountPlayProp.woodenBlock,
      CountPlayProp.miniFireTruck,
    ],
    CountPlayDropZone.toyCrate: [
      CountPlayProp.woodenBlock,
      CountPlayProp.miniFireTruck,
      CountPlayProp.trafficCone,
      CountPlayProp.fireHydrant,
    ],
    CountPlayDropZone.wovenBasket: [
      CountPlayProp.apple,
      CountPlayProp.tabbyCat,
      CountPlayProp.fireHydrant,
    ],
  };

  /// Returns the curated [CountPlayProp]s paired with [dropZone].
  static List<CountPlayProp> propsForDropZone(CountPlayDropZone dropZone) =>
      curatedDropZonePairings[dropZone]!;

  /// All 26 resolved Letter Find anchor PNG asset paths (`A`–`Z`).
  static List<String> get letterAnchorAssetPaths => [
        for (final anchor in letterAnchors) anchor.assetPath,
      ];

  /// All 6 Count Play prop PNG asset paths.
  static List<String> get countPlayPropAssetPaths => [
        for (final prop in CountPlayProp.values) prop.assetPath,
      ];

  /// All 3 Count Play open-top Drop Zone PNG asset paths.
  static List<String> get countPlayDropZoneAssetPaths => [
        for (final zone in CountPlayDropZone.values) zone.assetPath,
      ];

  /// The 30 net-new Warm Picture-Book PNGs introduced for v2 Activities.
  static List<String> get netNewActivityImageAssetPaths => [
        for (final anchor in letterAnchors)
          if (anchor.spriteFile.startsWith('activities/')) anchor.assetPath,
        imageAssetPath(propWoodenBlockSprite),
        fxStarAsset,
        ...countPlayDropZoneAssetPaths,
        homeCountPlayAsset,
      ];

  /// Every deduplicated PNG image referenced by v2 Activities (30 net-new plus
  /// 4 reused v1 World sprites).
  static List<String> get allActivityImageAssetPaths => List.unmodifiable({
        ...letterAnchorAssetPaths,
        ...countPlayPropAssetPaths,
        ...countPlayDropZoneAssetPaths,
        fxStarAsset,
        homeCountPlayAsset,
      });
}
