// Draws the loading page by day, with reduced motion, fading into the 3D shelf through Flutter
// GPU: run with `flutter test -t gpu -x preview --enable-impeller --enable-flutter-gpu`. Without
// it, it skips.
@Tags(['gpu'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../support/shop_tests.dart';

void main() => testShelfWalk(
  'with reduced motion the loading page only lights its bulbs and fades',
  phone: phones[0],
  night: false,
  reduced: true,
  script: loadingCalmWalk,
  sheet: 'loading-calm-3d',
  allowOverlap: loadingOverlap,
  eachModel: const Duration(milliseconds: 160),
);
