import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/gerak.dart' hide Element;
import 'package:gerak/tools.dart';
import 'package:motion_art/src/motion/artwork.dart';

void main() {
  test('plays every scene change, hurried or not, without a jump', () {
    final script = parseMotionScript(
      File('test/artwork_check.json').readAsStringSync(),
    );
    final report = checkMotion(artwork, script);
    expect(report.clean, isTrue, reason: '$report');
  }, timeout: const Timeout(Duration(minutes: 2)));

  group('the carried ball and line', () {
    late ManualClock clock;
    late Engine<String> engine;
    late Artwork art;

    setUp(() {
      clock = ManualClock();
      engine = createEngine(clock: clock, writer: CollectingWriter(clock));
      art = artworkWith(motionScene(engine, (name, _) => name));
    });
    tearDown(() => engine.dispose());

    void wait(double ms) {
      for (var t = 0.0; t < ms; t += 16) {
        clock.step(16);
      }
    }

    double read(String name, String key) =>
        engine.inspectNode(name)!.pose[key]!;

    test('forget a rest that is skipped as it begins', () {
      art.rest(9);
      wait(200);
      art.row();
      wait(6000);
      expect(read('line', 'drain'), closeTo(0, 1e-3));
      expect(read('line', 'curl'), closeTo(0, 1e-3));
      final radius = read('ball', 'r');
      wait(1150);
      expect(read('ball', 'r'), closeTo(radius, 1e-3));
    });

    test('are all that is left of earlier scenes', () {
      for (var round = 0; round < 3; round++) {
        art.squat();
        wait(3000);
        art.rest(3);
        wait(3000);
        art.row();
        wait(3000);
      }
      final scenes = {
        for (final element in engine.inspectAll())
          if (element.node.split(' of scene ') case [_, final scene]) scene,
      };
      expect(scenes, {'8'});
    });
  });
}
