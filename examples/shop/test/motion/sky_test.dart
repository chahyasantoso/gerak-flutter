import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/gerak.dart';
import 'package:gerak/tools.dart' show motionScene;
import 'package:shop/src/motion/sky.dart';

void main() {
  test('each shooting star streaks once a round, and is still in between', () {
    final clock = ManualClock();
    final writer = CollectingWriter<String>(clock);
    final engine = createEngine(clock: clock, writer: writer);
    skyWith(motionScene(engine, (name, _) => name));

    // The stars that changed, by the second in which they did.
    final changes = <int, Set<String>>{};
    final last = <String, String>{};
    while (clock.now() < 80000) {
      clock.step(1000 / 60);
      for (final Written(:time, :node, :pose) in writer.writes) {
        if (!node.startsWith('shooting star')) continue;
        final was = last[node];
        last[node] = '$pose';
        if (was == null || was == '$pose') continue;
        changes.putIfAbsent(time ~/ 1000, () => {}).add(node);
      }
      writer.writes.clear();
    }

    expect(changes, {
      6: {'shooting star 1'},
      17: {'shooting star 2'},
      18: {'shooting star 2'},
      29: {'shooting star 3'},
      42: {'shooting star 1'},
      53: {'shooting star 2'},
      54: {'shooting star 2'},
      65: {'shooting star 3'},
      78: {'shooting star 1'},
    });
  });
}
