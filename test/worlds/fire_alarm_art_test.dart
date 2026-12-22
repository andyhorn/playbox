import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _pngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final path in [
    'assets/images/fire_station_map.png',
    'assets/images/fire_station_scene_cottage.png',
    'assets/images/fire_station_scene_bakery.png',
    'assets/images/fire_station_scene_barn.png',
  ]) {
    test('$path is a 1366x1024 PNG', () async {
      final data = await rootBundle.load(path);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final header = ByteData.sublistView(bytes);

      expect(bytes.length, greaterThan(24));
      expect(bytes.sublist(0, 8), _pngSignature);
      expect(header.getUint32(16), 1366);
      expect(header.getUint32(20), 1024);
    });
  }
}
