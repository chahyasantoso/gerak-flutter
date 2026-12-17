// Draws the 3D shelf through Flutter GPU: run with
// `flutter test -t gpu -x preview --enable-impeller --enable-flutter-gpu`. Without it, it skips.
@Tags(['gpu'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../support/shop_tests.dart';

void main() => testShelfWalk(
  'the snowy day with its shelf',
  phone: phones[1],
  night: false,
  script: browseWalk,
  sheet: 'shop-phone-day-3d',
);
