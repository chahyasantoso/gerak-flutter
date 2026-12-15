import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:jar/src/domain/cookie.dart';
import 'package:jar/src/domain/flavour.dart';
import 'package:jar/src/domain/jar_effect.dart';
import 'package:jar/src/domain/slots.dart';
import 'package:jar/src/motion/jar_stage.dart';

void main() {
  late ManualClock clock;
  late JarStage stage;

  setUp(() {
    clock = ManualClock();
    stage = JarStage(clock: clock, random: () => 0.25, drawCrumb: (_, _, _) {});
  });
  tearDown(() => stage.dispose());

  void run(double ms) {
    for (var t = 0.0; t < ms; t += 16) {
      clock.step(16);
    }
  }

  test('a new cookie swoops along its path, turning smoothly with it, and lands upright in its slot', () {
    final cookie = Cookie(id: 1, flavour: Flavour.oat);
    stage.play(CookieAdded(cookie, [cookie]));
    final node = stage.shown.single.node;
    expect(node.pose['rotate'], closeTo(-50, 1e-6));

    final turns = <double>[];
    for (var t = 0; t < 44; t++) {
      run(16);
      turns.add(node.pose['rotate']!);
    }
    // It turns a little each frame with the path, never in a jump.
    for (var i = 1; i < turns.length; i++) {
      expect((turns[i] - turns[i - 1]).abs(), lessThan(12), reason: 'frame $i');
    }
    expect(turns.toSet().length, greaterThan(10));

    run(1000);
    final to = slot(0, 1);
    expect(node.pose['x'], closeTo(to['x'] ?? 0, 1e-6));
    expect(node.pose['y'], closeTo(to['y'] ?? 0, 1e-6));
    expect(node.pose['rotate'], closeTo(0, 1e-6));
  });
}
