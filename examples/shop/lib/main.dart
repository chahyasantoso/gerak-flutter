import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show FrameLog, SteadyBinding;

import 'app.dart';

void main() {
  SteadyBinding.ensureInitialized();
  FrameLog? frames;
  if (const bool.fromEnvironment('FRAMES')) {
    frames = FrameLog(onReport: FrameLog.printJson)..start();
  }
  // The shop is made for a portrait phone.
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(ShopApp(frames: frames));
}
