import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:playbox/ports/app_version_port.dart';
import 'package:playbox/ports/bundled_ambient_port.dart';
import 'package:playbox/ports/bundled_audio_port.dart';
import 'package:playbox/ports/bundled_rive_actor_port.dart';
import 'package:playbox/ports/bundled_voice_port.dart';
import 'package:playbox/ports/clock.dart';
import 'package:playbox/ports/shared_preferences_settings_store.dart';
import 'package:playbox/ui/playbox_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  final settings = await SharedPreferencesSettingsStore.create();
  final riveActors = await BundledRiveActorPort.create();
  final appVersion = await _loadAppVersion();
  runApp(
    PlayboxApp(
      audio: const BundledAudioPort(),
      ambient: const BundledAmbientPort(),
      voice: BundledVoicePort(),
      clock: const SystemClock(),
      settings: settings,
      riveActors: riveActors,
      appVersion: appVersion,
    ),
  );
}

Future<AppVersion?> _loadAppVersion() async {
  try {
    return await PackageInfoAppVersionPort().load();
  } on Object catch (error) {
    debugPrint(
      '[app_version] PackageInfo lookup failed ($error); hiding version.',
    );
    return null;
  }
}
