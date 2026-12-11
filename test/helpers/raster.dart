import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// Renders [draw] and returns its raw RGBA pixels.
Future<ByteData> rasterize(
  void Function(Canvas canvas) draw, {
  int width = 1366,
  int height = 1024,
}) async {
  final recorder = PictureRecorder();
  draw(Canvas(recorder));
  final picture = recorder.endRecording();
  final image = picture.toImageSync(width, height);
  final byteData = await image.toByteData(format: ImageByteFormat.rawRgba);
  image.dispose();
  picture.dispose();
  return byteData!;
}

/// The bounds of every pixel in [bytes] at least [minAlpha] opaque.
Rect litBounds(ByteData bytes, int width, {int minAlpha = 1}) {
  var left = width, top = 1 << 30, right = -1, bottom = -1;
  for (var i = 3; i < bytes.lengthInBytes; i += 4) {
    if (bytes.getUint8(i) < minAlpha) continue;
    final x = (i ~/ 4) % width;
    final y = (i ~/ 4) ~/ width;
    left = math.min(left, x);
    right = math.max(right, x);
    top = math.min(top, y);
    bottom = math.max(bottom, y);
  }
  return Rect.fromLTRB(
    left.toDouble(),
    top.toDouble(),
    right + 1.0,
    bottom + 1.0,
  );
}

/// The colour of the pixel at [point] in [bytes].
Color pixelAt(ByteData bytes, int width, Offset point) {
  final index = (point.dy.round() * width + point.dx.round()) * 4;
  return Color.fromARGB(
    bytes.getUint8(index + 3),
    bytes.getUint8(index),
    bytes.getUint8(index + 1),
    bytes.getUint8(index + 2),
  );
}
