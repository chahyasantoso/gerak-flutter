// Draws the 3D shelf through Flutter GPU: run with
// `flutter test -t gpu -x preview --enable-impeller --enable-flutter-gpu`. Without it, it skips.
@Tags(['gpu'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../support/shop_tests.dart';

void main() => testShelfWalk(
  'the look melts over the shelf',
  phone: phones[1],
  night: true,
  script: lookWalk,
  sheet: 'shop-phone-melt-3d',
);
