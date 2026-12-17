import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/make_arm.dart';

void main() {
  test('assets/arm.glb is what tool/make_arm.dart writes', () {
    expect(
      File('assets/arm.glb').readAsBytesSync(),
      buildArmGlb(),
      reason: 'run `dart run tool/make_arm.dart` after changing the tool',
    );
  });
}
