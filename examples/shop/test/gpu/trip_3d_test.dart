// A whole shopping trip over the 3D shelf by night, through Flutter GPU: run with
// `flutter test -t gpu -x preview --enable-impeller --enable-flutter-gpu`. Without it, it skips.
@Tags(['gpu'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../support/shop_tests.dart';

void main() => testShelfWalk(
  'a whole shopping trip over the shelf',
  phone: phones[1],
  night: true,
  script: tripWalk,
  sheet: 'trip-night-3d',
  allowOverlap: tripOverlap,
  form: orderForm,
);
