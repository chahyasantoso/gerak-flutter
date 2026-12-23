import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'src/steady_frames.dart';

void main() {
  SteadyBinding.ensureInitialized();
  // The shop is made for a portrait phone.
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const ShopApp());
}
