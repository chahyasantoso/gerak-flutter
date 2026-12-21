import 'dart:async';

import 'package:flutter_scene/scene.dart' show FlutterScene;

// A Flutter app installs flutter_scene's GPU host before `main`; a test has to do it itself.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  FlutterScene.ensureInitialized();
  await testMain();
}
