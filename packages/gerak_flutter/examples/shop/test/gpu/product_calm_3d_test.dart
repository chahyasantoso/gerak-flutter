// Draws the product page over the 3D shelf with reduced motion, through Flutter GPU: run with
// `flutter test -t gpu -x preview --enable-impeller --enable-flutter-gpu`. Without it, it skips.
@Tags(['gpu'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../support/shop_tests.dart';

void main() => testShelfWalk(
  'with reduced motion the product page over the shelf only fades',
  phone: phones[1],
  night: true,
  reduced: true,
  script: productWalk,
  sheet: 'product-calm-3d',
  allowOverlap: productOverlap,
);
