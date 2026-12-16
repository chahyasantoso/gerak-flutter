// Draws the product page over the 3D shelf through Flutter GPU: run with
// `flutter test -t gpu -x preview --enable-impeller --enable-flutter-gpu`. Without it, it skips.
@Tags(['gpu'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../support/shop_tests.dart';

void main() => testShelfWalk(
  'the product page over the shelf',
  phone: phones[1],
  night: true,
  script: productWalk,
  sheet: 'product-3d',
  allowOverlap: productOverlap,
);
