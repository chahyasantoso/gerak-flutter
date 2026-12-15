import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:lists/app.dart';

void main() {
  // Guards the delete flicker: with the slide offsets written a frame late, every item below the
  // deleted one is drawn in its new slot for one frame, which this reports as a jump.
  testWidgets('deleting in the Animated tab draws no item out of place', (
    tester,
  ) async {
    final report = await checkScene(
      tester,
      () => const ListsApp(count: 12),
      SceneScript.parse('''{"steps": [
        {"wait": 800},
        {"tap": {"tooltip": "Delete Water the plants"}},
        {"wait": 1400},
        {"tap": {"tooltip": "Add an item"}},
        {"wait": 1000}
      ]}'''),
      size: const Size(600, 900),
    );
    expect(report.clean, isTrue, reason: '$report');
    expect(report.moved, greaterThan(10));
  });
}
