import 'dart:math' as math;
import 'dart:ui';

/// Canonical identifiers for the starter Playbox coloring book pages.
enum ColoringPageId {
  /// Smiling Sun & fluffy clouds over a green meadow hill.
  sun,

  /// Friendly big-winged butterfly.
  butterfly,

  /// Sailboat bobbing on ocean waves.
  sailboat,

  /// Chunky space rocket blasting past a bright star.
  rocket,

  /// Happy long-neck dinosaur on a hill.
  dinosaur,

  /// Cozy sitting tabby cat.
  cat,

  /// Storybook cottage with a tree and lawn.
  house,

  /// Chunky rainbow arches between two puffy clouds.
  rainbow,
}

/// A drawing Tool in Coloring, chosen independently of the [ColoringColour].
///
/// Stroke Tools differ only in their fixed width; [eraser] paints
/// paper-cream back over earlier marks instead of adding a Colour.
enum ColoringTool {
  /// Thick wax crayon stroke.
  crayon(58.0, 'Crayon'),

  /// Thin pencil stroke for small details.
  pencil(20.0, 'Pencil'),

  /// Medium marker stroke, thinner than a crayon.
  marker(36.0, 'Marker'),

  /// Bucket that floods a whole region with the current Colour in one tap.
  /// It applies Fills, not strokes, so it has no stroke width.
  bucket(0.0, 'Bucket'),

  /// Wide paper-cream stroke that wipes marks back to clean paper.
  eraser(68.0, 'Eraser');

  const ColoringTool(this.strokeWidth, this.accessibilityLabel);

  /// Fixed brush diameter in virtual stage units for this Tool.
  ///
  /// Zero for [bucket], which fills a whole region instead of stroking.
  final double strokeWidth;

  /// Screen-reader and test-harness accessibility label (never shown as text).
  final String accessibilityLabel;

  /// Whether this Tool erases strokes back to clean paper inside a region.
  bool get isEraser => this == ColoringTool.eraser;

  /// Whether this Tool applies a Fill to a whole region in one tap.
  bool get isBucket => this == ColoringTool.bucket;
}

/// One Colour choice in the Coloring tray, chosen independently of the Tool.
///
/// There are exactly eight Colours; the Eraser is a [ColoringTool], not a
/// Colour.
class ColoringColour {
  /// Creates a colour with Warm Picture-Book styling.
  const ColoringColour({
    required this.id,
    required this.accessibilityLabel,
    required this.color,
    required this.lightColor,
    required this.darkColor,
    required this.wrapperColor,
  });

  /// Stable identifier for this colour.
  final String id;

  /// Screen-reader and test-harness accessibility label (never shown as text).
  final String accessibilityLabel;

  /// Main stroke colour.
  final Color color;

  /// Left highlight shade of this colour.
  final Color lightColor;

  /// Right shaded tone of this colour.
  final Color darkColor;

  /// Paper wrapper tint associated with this colour.
  final Color wrapperColor;
}

/// Curated Warm Picture-Book set of exactly eight Colours.
abstract final class ColoringPalette {
  /// Ordered Colours displayed along the bottom tray.
  static const List<ColoringColour> all = [
    ColoringColour(
      id: 'red',
      accessibilityLabel: 'Red',
      color: Color(0xFFE54B3C),
      lightColor: Color(0xFFF27366),
      darkColor: Color(0xFFBD3629),
      wrapperColor: Color(0xFFF6A196),
    ),
    ColoringColour(
      id: 'orange',
      accessibilityLabel: 'Orange',
      color: Color(0xFFF58A2C),
      lightColor: Color(0xFFFAA95E),
      darkColor: Color(0xFFCC6B16),
      wrapperColor: Color(0xFFFDC48E),
    ),
    ColoringColour(
      id: 'yellow',
      accessibilityLabel: 'Yellow',
      color: Color(0xFFF6C93D),
      lightColor: Color(0xFFFCE07A),
      darkColor: Color(0xFFD1A11D),
      wrapperColor: Color(0xFFFDEBA6),
    ),
    ColoringColour(
      id: 'green',
      accessibilityLabel: 'Green',
      color: Color(0xFF56A85E),
      lightColor: Color(0xFF81C787),
      darkColor: Color(0xFF3A8242),
      wrapperColor: Color(0xFFA7DAA9),
    ),
    ColoringColour(
      id: 'blue',
      accessibilityLabel: 'Blue',
      color: Color(0xFF3A8DDE),
      lightColor: Color(0xFF6FB1ED),
      darkColor: Color(0xFF246BB3),
      wrapperColor: Color(0xFFA1CFF5),
    ),
    ColoringColour(
      id: 'purple',
      accessibilityLabel: 'Purple',
      color: Color(0xFF8E5CC4),
      lightColor: Color(0xFFB289DC),
      darkColor: Color(0xFF6B3E9E),
      wrapperColor: Color(0xFFCBB1E8),
    ),
    ColoringColour(
      id: 'pink',
      accessibilityLabel: 'Pink',
      color: Color(0xFFEC6B99),
      lightColor: Color(0xFFF596B8),
      darkColor: Color(0xFFC44975),
      wrapperColor: Color(0xFFF9B8CF),
    ),
    ColoringColour(
      id: 'brown',
      accessibilityLabel: 'Brown',
      color: Color(0xFF8C5A3C),
      lightColor: Color(0xFFB07D5E),
      darkColor: Color(0xFF693E25),
      wrapperColor: Color(0xFFCFA78E),
    ),
  ];
}

/// One colorable outlined region on a [ColoringPageDefinition].
class ColoringRegion {
  /// Creates a region with closed virtual-stage [path] and coverage metadata.
  const ColoringRegion({
    required this.id,
    required this.path,
    this.isBackground = false,
  });

  /// Unique region identifier within its coloring page.
  final String id;

  /// Closed vector outline in virtual `1366×1024` stage coordinates.
  final Path path;

  /// Whether this region is the optional paper backdrop behind main subjects.
  ///
  /// Background regions are freely colorable, but do not block the page
  /// completion celebration once all foreground subject regions are colored.
  final bool isBackground;
}

/// Callback painting charming non-colorable ink details (eyes, smiles, panes)
/// on top of colored regions and outlines.
typedef ColoringDetailPainter = void Function(
  Canvas canvas,
  Color inkColor,
  double nightness,
);

/// Declarative specification for one toddler coloring book page.
class ColoringPageDefinition {
  /// Creates a coloring page with back-to-front [regions] and optional [paintDetails].
  const ColoringPageDefinition({
    required this.id,
    required this.accessibilityLabel,
    required this.regions,
    this.paintDetails,
  });

  /// Canonical page identifier.
  final ColoringPageId id;

  /// Accessibility label announcing this picture.
  final String accessibilityLabel;

  /// Colorable regions ordered from back (index 0) to front (last index).
  ///
  /// Rendering draws back-to-front so foreground regions cover background
  /// strokes cleanly, while hit-testing checks front-to-back.
  final List<ColoringRegion> regions;

  /// Optional non-colorable picture-book details painted above all outlines.
  final ColoringDetailPainter? paintDetails;

  /// Foreground subject regions that count toward the page celebration.
  Iterable<ColoringRegion> get subjectRegions =>
      regions.where((region) => !region.isBackground);
}

/// Built-in catalog of 8 bold, Warm Picture-Book coloring pages.
abstract final class ColoringPageCatalog {
  /// Centered coloring-book paper sheet on the `1366×1024` virtual stage,
  /// clear of the top-left Home button, top-right Parent Gate, side page arrows,
  /// and bottom crayon tray.
  static const Rect paperRect = Rect.fromLTWH(233, 68, 900, 744);

  /// Inset drawable area inside [paperRect] with a cozy cream paper margin.
  static const Rect artRect = Rect.fromLTWH(257, 92, 852, 696);

  static List<ColoringPageDefinition>? _cachedPages;

  /// Ordered list of the 8 starter coloring pages.
  static List<ColoringPageDefinition> get pages =>
      _cachedPages ??= List.unmodifiable([
        _buildSunPage(),
        _buildButterflyPage(),
        _buildSailboatPage(),
        _buildRocketPage(),
        _buildDinosaurPage(),
        _buildCatPage(),
        _buildHousePage(),
        _buildRainbowPage(),
      ]);

  static Path _backgroundPath() {
    return Path()
      ..addRRect(
        RRect.fromRectAndRadius(artRect, const Radius.circular(24)),
      );
  }

  static Path _cloudPath(Offset center, double scale) {
    var cloud = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: center + Offset(0, 18 * scale),
            width: 176 * scale,
            height: 68 * scale,
          ),
          Radius.circular(34 * scale),
        ),
      );
    final puffs = [
      (Offset(-58 * scale, 10 * scale), 42 * scale),
      (Offset(-18 * scale, -22 * scale), 52 * scale),
      (Offset(32 * scale, -14 * scale), 46 * scale),
      (Offset(64 * scale, 12 * scale), 38 * scale),
    ];
    for (final (offset, r) in puffs) {
      cloud = Path.combine(
        PathOperation.union,
        cloud,
        Path()..addOval(Rect.fromCircle(center: center + offset, radius: r)),
      );
    }
    return cloud;
  }

  static Path _scallopedSunRays(Offset center, double innerR, double outerR) {
    const rayCount = 12;
    final path = Path();
    for (var i = 0; i < rayCount; i++) {
      final a0 = (i * 2 * math.pi) / rayCount;
      final aMid = ((i + 0.5) * 2 * math.pi) / rayCount;
      final a1 = ((i + 1) * 2 * math.pi) / rayCount;
      final p0 = Offset(
        center.dx + math.cos(a0) * innerR,
        center.dy + math.sin(a0) * innerR,
      );
      final pTip = Offset(
        center.dx + math.cos(aMid) * outerR,
        center.dy + math.sin(aMid) * outerR,
      );
      final p1 = Offset(
        center.dx + math.cos(a1) * innerR,
        center.dy + math.sin(a1) * innerR,
      );
      if (i == 0) {
        path.moveTo(p0.dx, p0.dy);
      }
      path.quadraticBezierTo(pTip.dx, pTip.dy, p1.dx, p1.dy);
    }
    path.close();
    return path;
  }

  static Path _starPath(Offset center, double outerR, double innerR) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final angle = -math.pi / 2 + i * math.pi / 5;
      final r = i.isEven ? outerR : innerR;
      final pt = Offset(
        center.dx + math.cos(angle) * r,
        center.dy + math.sin(angle) * r,
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    return path;
  }

  static Path _clipToArt(Path path) =>
      Path.combine(PathOperation.intersect, path, _backgroundPath());

  // ---------------------------------------------------------------------------
  // 1. Smiling Sun & Clouds
  // ---------------------------------------------------------------------------
  static ColoringPageDefinition _buildSunPage() {
    const sunCenter = Offset(683, 360);
    final hillPath = _clipToArt(
      Path()
        ..moveTo(artRect.left - 10, 628)
        ..quadraticBezierTo(490, 535, 683, 600)
        ..quadraticBezierTo(885, 665, artRect.right + 10, 580)
        ..lineTo(artRect.right + 10, artRect.bottom + 10)
        ..lineTo(artRect.left - 10, artRect.bottom + 10)
        ..close(),
    );
    final raysHalo = _scallopedSunRays(sunCenter, 134, 245);
    final sunFace = Path()
      ..addOval(Rect.fromCircle(center: sunCenter, radius: 130));
    final leftCloud = _cloudPath(const Offset(418, 488), 1.05);
    final rightCloud = _cloudPath(const Offset(948, 468), 1.0);

    return ColoringPageDefinition(
      id: ColoringPageId.sun,
      accessibilityLabel: 'Smiling Sun',
      regions: [
        ColoringRegion(id: 'sky', path: _backgroundPath(), isBackground: true),
        ColoringRegion(id: 'hill', path: hillPath),
        ColoringRegion(id: 'sunRays', path: raysHalo),
        ColoringRegion(id: 'sunFace', path: sunFace),
        ColoringRegion(id: 'leftCloud', path: leftCloud),
        ColoringRegion(id: 'rightCloud', path: rightCloud),
      ],
      paintDetails: (canvas, inkColor, nightness) {
        _paintFriendlyFace(
          canvas,
          center: sunCenter,
          eyeSpread: 44,
          eyeY: -18,
          eyeRadius: 11,
          smileWidth: 52,
          smileY: 22,
          inkColor: inkColor,
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 2. Friendly Butterfly
  // ---------------------------------------------------------------------------
  static ColoringPageDefinition _buildButterflyPage() {
    const cx = 683.0;
    const cy = 448.0;

    final upperLeftWing = Path()
      ..moveTo(cx - 24, cy - 30)
      ..cubicTo(cx - 105, cy - 220, cx - 345, cy - 230, cx - 335, cy - 55)
      ..cubicTo(cx - 328, cy + 40, cx - 155, cy + 48, cx - 24, cy + 12)
      ..close();

    final upperRightWing = Path()
      ..moveTo(cx + 24, cy - 30)
      ..cubicTo(cx + 105, cy - 220, cx + 345, cy - 230, cx + 335, cy - 55)
      ..cubicTo(cx + 328, cy + 40, cx + 155, cy + 48, cx + 24, cy + 12)
      ..close();

    final lowerLeftWing = Path()
      ..moveTo(cx - 22, cy + 18)
      ..cubicTo(cx - 150, cy + 25, cx - 278, cy + 105, cx - 245, cy + 215)
      ..cubicTo(cx - 210, cy + 295, cx - 72, cy + 250, cx - 20, cy + 120)
      ..close();

    final lowerRightWing = Path()
      ..moveTo(cx + 22, cy + 18)
      ..cubicTo(cx + 150, cy + 25, cx + 278, cy + 105, cx + 245, cy + 215)
      ..cubicTo(cx + 210, cy + 295, cx + 72, cy + 250, cx + 20, cy + 120)
      ..close();

    final leftWingSpot = Path()
      ..addOval(Rect.fromCircle(center: const Offset(cx - 196, cy - 72), radius: 52));
    final rightWingSpot = Path()
      ..addOval(Rect.fromCircle(center: const Offset(cx + 196, cy - 72), radius: 52));

    final body = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: const Offset(cx, cy + 56), width: 78, height: 245),
          const Radius.circular(39),
        ),
      );

    final head = Path()
      ..addOval(Rect.fromCircle(center: const Offset(cx, cy - 92), radius: 60));

    return ColoringPageDefinition(
      id: ColoringPageId.butterfly,
      accessibilityLabel: 'Friendly Butterfly',
      regions: [
        ColoringRegion(id: 'paper', path: _backgroundPath(), isBackground: true),
        ColoringRegion(id: 'upperLeftWing', path: upperLeftWing),
        ColoringRegion(id: 'upperRightWing', path: upperRightWing),
        ColoringRegion(id: 'lowerLeftWing', path: lowerLeftWing),
        ColoringRegion(id: 'lowerRightWing', path: lowerRightWing),
        ColoringRegion(id: 'leftWingSpot', path: leftWingSpot),
        ColoringRegion(id: 'rightWingSpot', path: rightWingSpot),
        ColoringRegion(id: 'body', path: body),
        ColoringRegion(id: 'head', path: head),
      ],
      paintDetails: (canvas, inkColor, nightness) {
        final stroke = Paint()
          ..color = inkColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7.5
          ..strokeCap = StrokeCap.round;
        // Curled antennae
        final leftAntenna = Path()
          ..moveTo(cx - 24, cy - 144)
          ..quadraticBezierTo(cx - 64, cy - 232, cx - 108, cy - 210);
        final rightAntenna = Path()
          ..moveTo(cx + 24, cy - 144)
          ..quadraticBezierTo(cx + 64, cy - 232, cx + 108, cy - 210);
        canvas.drawPath(leftAntenna, stroke);
        canvas.drawPath(rightAntenna, stroke);
        canvas.drawCircle(const Offset(cx - 108, cy - 210), 12, Paint()..color = inkColor);
        canvas.drawCircle(const Offset(cx + 108, cy - 210), 12, Paint()..color = inkColor);

        // Gentle body stripes
        for (final y in const [cy + 8.0, cy + 60.0, cy + 112.0]) {
          canvas.drawLine(Offset(cx - 32, y), Offset(cx + 32, y), stroke..strokeWidth = 5.5);
        }

        _paintFriendlyFace(
          canvas,
          center: const Offset(cx, cy - 92),
          eyeSpread: 22,
          eyeY: -8,
          eyeRadius: 7.5,
          smileWidth: 28,
          smileY: 16,
          inkColor: inkColor,
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 3. Sailboat on the Sea
  // ---------------------------------------------------------------------------
  static ColoringPageDefinition _buildSailboatPage() {
    final waves = _clipToArt(
      Path()
        ..moveTo(artRect.left - 10, 622)
        ..quadraticBezierTo(360, 582, 465, 622)
        ..quadraticBezierTo(570, 662, 683, 622)
        ..quadraticBezierTo(796, 582, 901, 622)
        ..quadraticBezierTo(1006, 662, artRect.right + 10, 622)
        ..lineTo(artRect.right + 10, artRect.bottom + 10)
        ..lineTo(artRect.left - 10, artRect.bottom + 10)
        ..close(),
    );

    final hull = Path()
      ..moveTo(418, 522)
      ..lineTo(948, 522)
      ..quadraticBezierTo(918, 650, 822, 660)
      ..lineTo(544, 660)
      ..quadraticBezierTo(448, 650, 418, 522)
      ..close();

    final leftSail = Path()
      ..moveTo(664, 198)
      ..lineTo(664, 496)
      ..lineTo(440, 496)
      ..quadraticBezierTo(525, 315, 664, 198)
      ..close();

    final rightSail = Path()
      ..moveTo(696, 232)
      ..quadraticBezierTo(824, 345, 892, 496)
      ..lineTo(696, 496)
      ..close();

    final flag = Path()
      ..moveTo(676, 134)
      ..lineTo(792, 166)
      ..lineTo(676, 196)
      ..close();

    final cornerSun = Path()
      ..addOval(Rect.fromCircle(center: const Offset(376, 210), radius: 72));

    return ColoringPageDefinition(
      id: ColoringPageId.sailboat,
      accessibilityLabel: 'Sailboat',
      regions: [
        ColoringRegion(id: 'sky', path: _backgroundPath(), isBackground: true),
        ColoringRegion(id: 'sun', path: cornerSun),
        ColoringRegion(id: 'leftSail', path: leftSail),
        ColoringRegion(id: 'rightSail', path: rightSail),
        ColoringRegion(id: 'flag', path: flag),
        ColoringRegion(id: 'hull', path: hull),
        ColoringRegion(id: 'waves', path: waves),
      ],
      paintDetails: (canvas, inkColor, nightness) {
        final mastPaint = Paint()
          ..color = inkColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round;
        // Wooden mast
        canvas.drawLine(const Offset(680, 132), const Offset(680, 522), mastPaint);
        // Three cozy round portholes on the hull
        final portStroke = Paint()
          ..color = inkColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.5;
        for (final x in const [568.0, 683.0, 798.0]) {
          canvas.drawCircle(Offset(x, 582), 20, portStroke);
        }
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 4. Space Rocket
  // ---------------------------------------------------------------------------
  static ColoringPageDefinition _buildRocketPage() {
    const cx = 636.0;
    final leftFin = Path()
      ..moveTo(cx - 102, 466)
      ..quadraticBezierTo(cx - 210, 520, cx - 216, 646)
      ..quadraticBezierTo(cx - 144, 610, cx - 94, 594)
      ..close();

    final rightFin = Path()
      ..moveTo(cx + 102, 466)
      ..quadraticBezierTo(cx + 210, 520, cx + 216, 646)
      ..quadraticBezierTo(cx + 144, 610, cx + 94, 594)
      ..close();

    final flame = Path()
      ..moveTo(cx - 64, 608)
      ..quadraticBezierTo(cx - 88, 696, cx, 756)
      ..quadraticBezierTo(cx + 88, 696, cx + 64, 608)
      ..close();

    final body = Path()
      ..moveTo(cx - 102, 290)
      ..lineTo(cx + 102, 290)
      ..quadraticBezierTo(cx + 124, 468, cx + 88, 608)
      ..lineTo(cx - 88, 608)
      ..quadraticBezierTo(cx - 124, 468, cx - 102, 290)
      ..close();

    final noseCone = Path()
      ..moveTo(cx, 126)
      ..quadraticBezierTo(cx + 96, 198, cx + 102, 290)
      ..lineTo(cx - 102, 290)
      ..quadraticBezierTo(cx - 96, 198, cx, 126)
      ..close();

    final porthole = Path()
      ..addOval(Rect.fromCircle(center: const Offset(cx, 424), radius: 66));

    final bigStar = _starPath(const Offset(962, 264), 86, 42);

    return ColoringPageDefinition(
      id: ColoringPageId.rocket,
      accessibilityLabel: 'Space Rocket',
      regions: [
        ColoringRegion(id: 'space', path: _backgroundPath(), isBackground: true),
        ColoringRegion(id: 'bigStar', path: bigStar),
        ColoringRegion(id: 'flame', path: flame),
        ColoringRegion(id: 'leftFin', path: leftFin),
        ColoringRegion(id: 'rightFin', path: rightFin),
        ColoringRegion(id: 'body', path: body),
        ColoringRegion(id: 'noseCone', path: noseCone),
        ColoringRegion(id: 'porthole', path: porthole),
      ],
      paintDetails: (canvas, inkColor, nightness) {
        final ringPaint = Paint()
          ..color = inkColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.5;
        // Double porthole rim
        canvas.drawCircle(const Offset(cx, 424), 48, ringPaint);
        // Little twinkling background stars (outline accents)
        for (final pos in const [
          Offset(352, 232),
          Offset(396, 404),
          Offset(978, 520),
        ]) {
          canvas.drawCircle(pos, 8, Paint()..color = inkColor);
        }
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 5. Happy Dinosaur
  // ---------------------------------------------------------------------------
  static ColoringPageDefinition _buildDinosaurPage() {
    final hill = _clipToArt(
      Path()
        ..moveTo(artRect.left - 10, 658)
        ..quadraticBezierTo(683, 610, artRect.right + 10, 658)
        ..lineTo(artRect.right + 10, artRect.bottom + 10)
        ..lineTo(artRect.left - 10, artRect.bottom + 10)
        ..close(),
    );

    final tail = Path()
      ..moveTo(540, 494)
      ..quadraticBezierTo(380, 524, 306, 434)
      ..quadraticBezierTo(318, 594, 524, 618)
      ..close();

    final backPlate1 = Path()
      ..addOval(Rect.fromCircle(center: const Offset(552, 404), radius: 46));
    final backPlate2 = Path()
      ..addOval(Rect.fromCircle(center: const Offset(644, 376), radius: 50));
    final backPlate3 = Path()
      ..addOval(Rect.fromCircle(center: const Offset(736, 396), radius: 46));

    // Rounded dino body + two sturdy legs merged seamlessly
    var body = Path()
      ..addOval(
        Rect.fromCenter(center: const Offset(650, 520), width: 320, height: 224),
      );
    body = Path.combine(
      PathOperation.union,
      body,
      Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(530, 560, 74, 128),
            const Radius.circular(30),
          ),
        ),
    );
    body = Path.combine(
      PathOperation.union,
      body,
      Path()
        ..addRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(704, 560, 74, 128),
            const Radius.circular(30),
          ),
        ),
    );

    final belly = Path()
      ..addOval(
        Rect.fromCenter(center: const Offset(662, 558), width: 174, height: 120),
      );

    // Friendly long neck and rounded head
    var headAndNeck = Path()
      ..moveTo(758, 456)
      ..quadraticBezierTo(810, 326, 836, 250)
      ..lineTo(926, 286)
      ..quadraticBezierTo(880, 396, 818, 536)
      ..close();
    headAndNeck = Path.combine(
      PathOperation.union,
      headAndNeck,
      Path()
        ..addOval(
          Rect.fromCenter(center: const Offset(926, 254), width: 196, height: 140),
        ),
    );

    final sun = Path()
      ..addOval(Rect.fromCircle(center: const Offset(394, 214), radius: 68));

    return ColoringPageDefinition(
      id: ColoringPageId.dinosaur,
      accessibilityLabel: 'Happy Dinosaur',
      regions: [
        ColoringRegion(id: 'sky', path: _backgroundPath(), isBackground: true),
        ColoringRegion(id: 'sun', path: sun),
        ColoringRegion(id: 'hill', path: hill),
        ColoringRegion(id: 'backPlate1', path: backPlate1),
        ColoringRegion(id: 'backPlate2', path: backPlate2),
        ColoringRegion(id: 'backPlate3', path: backPlate3),
        ColoringRegion(id: 'tail', path: tail),
        ColoringRegion(id: 'body', path: body),
        ColoringRegion(id: 'belly', path: belly),
        ColoringRegion(id: 'headAndNeck', path: headAndNeck),
      ],
      paintDetails: (canvas, inkColor, nightness) {
        // Dino eye, nostril, and big friendly smile
        canvas.drawCircle(const Offset(940, 232), 11, Paint()..color = inkColor);
        canvas.drawCircle(const Offset(994, 240), 5.5, Paint()..color = inkColor);
        final smile = Path()
          ..moveTo(928, 284)
          ..quadraticBezierTo(976, 304, 1006, 276);
        canvas.drawPath(
          smile,
          Paint()
            ..color = inkColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7
            ..strokeCap = StrokeCap.round,
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 6. Cozy Cat
  // ---------------------------------------------------------------------------
  static ColoringPageDefinition _buildCatPage() {
    const cx = 683.0;
    final cushion = Path()
      ..addOval(
        Rect.fromCenter(center: const Offset(cx, 694), width: 560, height: 132),
      );

    final tail = Path()
      ..moveTo(cx + 128, 636)
      ..cubicTo(cx + 276, 650, cx + 310, 506, cx + 242, 434)
      ..cubicTo(cx + 206, 396, cx + 162, 436, cx + 194, 476)
      ..cubicTo(cx + 228, 520, cx + 208, 586, cx + 122, 578)
      ..close();

    final body = Path()
      ..addOval(
        Rect.fromCenter(center: const Offset(cx, 548), width: 296, height: 294),
      );

    final belly = Path()
      ..addOval(
        Rect.fromCenter(center: const Offset(cx, 574), width: 162, height: 176),
      );

    final leftEar = Path()
      ..moveTo(cx - 132, 276)
      ..quadraticBezierTo(cx - 154, 148, cx - 104, 134)
      ..quadraticBezierTo(cx - 52, 138, cx - 34, 224)
      ..close();

    final rightEar = Path()
      ..moveTo(cx + 132, 276)
      ..quadraticBezierTo(cx + 154, 148, cx + 104, 134)
      ..quadraticBezierTo(cx + 52, 138, cx + 34, 224)
      ..close();

    final head = Path()
      ..addOval(
        Rect.fromCenter(center: const Offset(cx, 314), width: 288, height: 236),
      );

    final collar = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: const Offset(cx, 434), width: 176, height: 42),
          const Radius.circular(21),
        ),
      );

    return ColoringPageDefinition(
      id: ColoringPageId.cat,
      accessibilityLabel: 'Cozy Cat',
      regions: [
        ColoringRegion(id: 'room', path: _backgroundPath(), isBackground: true),
        ColoringRegion(id: 'cushion', path: cushion),
        ColoringRegion(id: 'tail', path: tail),
        ColoringRegion(id: 'body', path: body),
        ColoringRegion(id: 'belly', path: belly),
        ColoringRegion(id: 'leftEar', path: leftEar),
        ColoringRegion(id: 'rightEar', path: rightEar),
        ColoringRegion(id: 'head', path: head),
        ColoringRegion(id: 'collar', path: collar),
      ],
      paintDetails: (canvas, inkColor, nightness) {
        final stroke = Paint()
          ..color = inkColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.5
          ..strokeCap = StrokeCap.round;

        // Cute cat eyes
        canvas.drawCircle(const Offset(cx - 56, 296), 11, Paint()..color = inkColor);
        canvas.drawCircle(const Offset(cx + 56, 296), 11, Paint()..color = inkColor);

        // Little triangular nose
        final nose = Path()
          ..moveTo(cx - 16, 324)
          ..lineTo(cx + 16, 324)
          ..lineTo(cx, 344)
          ..close();
        canvas.drawPath(nose, Paint()..color = inkColor);

        // Cat ":3" mouth
        final mouth = Path()
          ..moveTo(cx - 32, 356)
          ..quadraticBezierTo(cx - 16, 374, cx, 354)
          ..quadraticBezierTo(cx + 16, 374, cx + 32, 356);
        canvas.drawPath(mouth, stroke);

        // Whiskers
        for (final dy in const [-12.0, 12.0]) {
          canvas.drawLine(Offset(cx - 96, 328 + dy), Offset(cx - 168, 320 + dy * 1.4), stroke);
          canvas.drawLine(Offset(cx + 96, 328 + dy), Offset(cx + 168, 320 + dy * 1.4), stroke);
        }
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 7. Storybook House
  // ---------------------------------------------------------------------------
  static ColoringPageDefinition _buildHousePage() {
    final lawn = _clipToArt(
      Path()
        ..moveTo(artRect.left - 10, 650)
        ..quadraticBezierTo(683, 620, artRect.right + 10, 650)
        ..lineTo(artRect.right + 10, artRect.bottom + 10)
        ..lineTo(artRect.left - 10, artRect.bottom + 10)
        ..close(),
    );

    final chimney = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(658, 174, 66, 134),
          const Radius.circular(12),
        ),
      );

    final walls = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(354, 384, 384, 286),
          const Radius.circular(16),
        ),
      );

    final roof = Path()
      ..moveTo(312, 404)
      ..lineTo(546, 182)
      ..lineTo(780, 404)
      ..close();

    final door = Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          const Rect.fromLTWH(410, 488, 112, 182),
          topLeft: const Radius.circular(56),
          topRight: const Radius.circular(56),
        ),
      );

    final window = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(572, 476, 122, 114),
          const Radius.circular(18),
        ),
      );

    final treeTrunk = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(916, 474, 68, 196),
          const Radius.circular(14),
        ),
      );

    var treeCanopy = Path()
      ..addOval(Rect.fromCircle(center: const Offset(950, 368), radius: 102));
    for (final (dx, dy, r) in const [
      (-62.0, 26.0, 70.0),
      (62.0, 26.0, 70.0),
      (0.0, -54.0, 72.0),
    ]) {
      treeCanopy = Path.combine(
        PathOperation.union,
        treeCanopy,
        Path()
          ..addOval(
            Rect.fromCircle(center: Offset(950 + dx, 368 + dy), radius: r),
          ),
      );
    }

    return ColoringPageDefinition(
      id: ColoringPageId.house,
      accessibilityLabel: 'Storybook House',
      regions: [
        ColoringRegion(id: 'sky', path: _backgroundPath(), isBackground: true),
        ColoringRegion(id: 'lawn', path: lawn),
        ColoringRegion(id: 'chimney', path: chimney),
        ColoringRegion(id: 'walls', path: walls),
        ColoringRegion(id: 'roof', path: roof),
        ColoringRegion(id: 'door', path: door),
        ColoringRegion(id: 'window', path: window),
        ColoringRegion(id: 'treeTrunk', path: treeTrunk),
        ColoringRegion(id: 'treeCanopy', path: treeCanopy),
      ],
      paintDetails: (canvas, inkColor, nightness) {
        final stroke = Paint()
          ..color = inkColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.5
          ..strokeCap = StrokeCap.round;
        // Window crossbars
        canvas.drawLine(const Offset(633, 476), const Offset(633, 590), stroke);
        canvas.drawLine(const Offset(572, 533), const Offset(694, 533), stroke);
        // Doorknob
        canvas.drawCircle(const Offset(498, 586), 10, Paint()..color = inkColor);
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 8. Rainbow & Clouds
  // ---------------------------------------------------------------------------
  static ColoringPageDefinition _buildRainbowPage() {
    const center = Offset(683, 622);

    Path archBand(double outerR, double innerR) {
      final outer = Path()
        ..addArc(
          Rect.fromCircle(center: center, radius: outerR),
          math.pi,
          math.pi,
        )
        ..close();
      final inner = Path()
        ..addArc(
          Rect.fromCircle(center: center, radius: innerR),
          math.pi,
          math.pi,
        )
        ..close();
      return Path.combine(PathOperation.difference, outer, inner);
    }

    final band1 = archBand(356, 286);
    final band2 = archBand(286, 218);
    final band3 = archBand(218, 152);
    final band4 = archBand(152, 88);
    final leftCloud = _cloudPath(const Offset(426, 616), 1.22);
    final rightCloud = _cloudPath(const Offset(940, 616), 1.22);

    return ColoringPageDefinition(
      id: ColoringPageId.rainbow,
      accessibilityLabel: 'Rainbow and Clouds',
      regions: [
        ColoringRegion(id: 'sky', path: _backgroundPath(), isBackground: true),
        ColoringRegion(id: 'band1', path: band1),
        ColoringRegion(id: 'band2', path: band2),
        ColoringRegion(id: 'band3', path: band3),
        ColoringRegion(id: 'band4', path: band4),
        ColoringRegion(id: 'leftCloud', path: leftCloud),
        ColoringRegion(id: 'rightCloud', path: rightCloud),
      ],
      paintDetails: (canvas, inkColor, nightness) {
        _paintFriendlyFace(
          canvas,
          center: const Offset(426, 628),
          eyeSpread: 32,
          eyeY: -8,
          eyeRadius: 7.5,
          smileWidth: 32,
          smileY: 14,
          inkColor: inkColor,
        );
        _paintFriendlyFace(
          canvas,
          center: const Offset(940, 628),
          eyeSpread: 32,
          eyeY: -8,
          eyeRadius: 7.5,
          smileWidth: 32,
          smileY: 14,
          inkColor: inkColor,
        );
      },
    );
  }

  static void _paintFriendlyFace(
    Canvas canvas, {
    required Offset center,
    required double eyeSpread,
    required double eyeY,
    required double eyeRadius,
    required double smileWidth,
    required double smileY,
    required Color inkColor,
  }) {
    final fill = Paint()..color = inkColor;
    canvas.drawCircle(center + Offset(-eyeSpread, eyeY), eyeRadius, fill);
    canvas.drawCircle(center + Offset(eyeSpread, eyeY), eyeRadius, fill);
    final smile = Path()
      ..moveTo(center.dx - smileWidth / 2, center.dy + smileY)
      ..quadraticBezierTo(
        center.dx,
        center.dy + smileY + smileWidth * 0.45,
        center.dx + smileWidth / 2,
        center.dy + smileY,
      );
    canvas.drawPath(
      smile,
      Paint()
        ..color = inkColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..strokeCap = StrokeCap.round,
    );
  }
}
