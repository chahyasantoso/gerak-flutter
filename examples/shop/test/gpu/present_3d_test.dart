// Draws a present flying from the 3D turntable into the sack through Flutter GPU: run with
// `flutter test -t gpu -x preview --enable-impeller --enable-flutter-gpu`. Without it, it skips.
@Tags(['gpu'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../support/shop_tests.dart';

void main() => testShelfWalk(
  'a present flies into the sack',
  phone: phones[1],
  night: true,
  script: presentWalk,
  sheet: 'present-3d',
  allowOverlap: productOverlap,
);
