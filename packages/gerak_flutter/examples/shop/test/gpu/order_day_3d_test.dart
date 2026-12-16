// Draws the order page over the 3D shelf by day, through Flutter GPU: run with
// `flutter test -t gpu -x preview --enable-impeller --enable-flutter-gpu`. Without it, it skips.
@Tags(['gpu'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../support/shop_tests.dart';

void main() => testShelfWalk(
  'the order page over the shelf',
  phone: phones[2],
  night: false,
  script: orderWalk,
  sheet: 'order-day-3d',
  allowOverlap: orderOverlap,
  form: orderForm,
);
