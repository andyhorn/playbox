import 'package:package_info_plus/package_info_plus.dart';

/// Immutable app version, split as recorded in `pubspec.yaml`'s `version:`
/// (`<version>+<buildNumber>`).
class AppVersion {
  /// Creates an [AppVersion] from its marketing [version] and [buildNumber].
  const AppVersion({required this.version, required this.buildNumber});

  /// Marketing version, e.g. `1.0.0`.
  final String version;

  /// Build number, e.g. `1`.
  final String buildNumber;

  /// Display form shown in Parent Corner, e.g. `Version 1.0.0+1`.
  String get display => 'Version $version+$buildNumber';

  @override
  bool operator ==(Object other) =>
      other is AppVersion &&
      other.version == version &&
      other.buildNumber == buildNumber;

  @override
  int get hashCode => Object.hash(version, buildNumber);
}

/// Edge port for reading the app version baked into the native bundle.
abstract interface class AppVersionPort {
  /// Returns the app version, or throws when the platform lookup fails.
  Future<AppVersion> load();
}

/// [AppVersionPort] backed by `package_info_plus`.
///
/// This is the only file that imports `package:package_info_plus`.
class PackageInfoAppVersionPort implements AppVersionPort {
  /// Creates a port.
  ///
  /// [loadPackageInfo] defaults to [PackageInfo.fromPlatform] and is
  /// injectable for tests.
  PackageInfoAppVersionPort({
    Future<PackageInfo> Function()? loadPackageInfo,
  }) : _loadPackageInfo = loadPackageInfo ?? PackageInfo.fromPlatform;

  final Future<PackageInfo> Function() _loadPackageInfo;

  @override
  Future<AppVersion> load() async {
    final info = await _loadPackageInfo();
    return AppVersion(version: info.version, buildNumber: info.buildNumber);
  }
}
