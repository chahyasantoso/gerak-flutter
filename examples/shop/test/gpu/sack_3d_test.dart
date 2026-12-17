// Draws the sack's page over the 3D shelf, its toys flown in as presents through Flutter GPU: run with
// `flutter test -t gpu -x preview --enable-impeller --enable-flutter-gpu`. Without it, it skips.
@Tags(['gpu'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../support/shop_tests.dart';

void main() => testShelfWalk(
  'the sack over the shelf',
  phone: phones[0],
  night: true,
  script: sackWalk,
  sheet: 'sack-3d',
  allowOverlap: sackOverlap,
);
