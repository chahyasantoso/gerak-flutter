// Draws the loading page lifting away into the 3D shelf through Flutter GPU: run with
// `flutter test -t gpu -x preview --enable-impeller --enable-flutter-gpu`. Without it, it skips.
@Tags(['gpu'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../support/shop_tests.dart';

void main() => testShelfWalk(
  'the loading page lights a bulb for each model and lifts away into the shop',
  phone: phones[1],
  night: true,
  script: loadingWalk,
  sheet: 'loading-3d',
  allowOverlap: loadingOverlap,
  eachModel: const Duration(milliseconds: 160),
);
