import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:playbox/ports/app_version_port.dart';

void main() {
  test('AppVersion displays as Version <version>+<buildNumber>', () {
    const version = AppVersion(version: '1.0.0', buildNumber: '1');
    expect(version.display, 'Version 1.0.0+1');
  });

  test('AppVersion equality uses version and buildNumber', () {
    expect(
      const AppVersion(version: '1.2.3', buildNumber: '42'),
      equals(const AppVersion(version: '1.2.3', buildNumber: '42')),
    );
    expect(
      const AppVersion(version: '1.2.3', buildNumber: '42'),
      isNot(equals(const AppVersion(version: '1.2.3', buildNumber: '43'))),
    );
    expect(
      const AppVersion(version: '1.2.3', buildNumber: '42'),
      isNot(equals(const AppVersion(version: '1.2.4', buildNumber: '42'))),
    );
  });

  test('PackageInfoAppVersionPort maps PackageInfo to AppVersion', () async {
    final port = PackageInfoAppVersionPort(
      loadPackageInfo: () async => PackageInfo(
        appName: 'Playbox',
        packageName: 'com.embercitystudio.playbox',
        version: '1.0.0',
        buildNumber: '1',
      ),
    );

    expect(
      await port.load(),
      equals(const AppVersion(version: '1.0.0', buildNumber: '1')),
    );
  });
}
