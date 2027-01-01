import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

MotionInputs _later<N>(MotionScene<N> scene) {
  final el = scene.engine.element(scene.node('card'), const {'x': 0});
  return {
    'go': () => el.jumpTo({'x': 300}, at: scene.engine.time().current + 200),
  };
}

void main() {
  test('a jumpTo that waits is a jump on purpose for the checks', () {
    final report = checkMotion(
      _later,
      const MotionScript(
        bursts: [
          [CallStep('go')],
        ],
      ),
    );
    expect(report.jumps, isEmpty, reason: '$report');
  });

  test('and for the writer, when it comes and only if it moves anything', () {
    final b = bench();
    final node = Node('card');
    b.engine.element(node, const {'x': 0})
      ..jumpTo({'x': 300}, at: 100)
      ..jumpTo({'x': 300}, at: 200);
    drive(b.clock, everyMs(0, 300));
    expect(b.writer.cuts.map((cut) => cut.time), [100]);
  });

  test('a jumpTo refuses what is not a number', () {
    final el = bench().engine.element(Node('card'), const {'x': 0});
    expect(() => el.jumpTo({'x': double.nan}), throwsRangeError);
  });
}
