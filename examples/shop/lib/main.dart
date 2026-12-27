import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show SteadyBinding;

import 'app.dart';

void main() {
  SteadyBinding.ensureInitialized();
  // The shop is made for a portrait phone.
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const ShopApp());
}
