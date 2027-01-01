import 'dart:convert';

import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

/// A row of boxes, as typed inputs: `push(slot, ms)` slides box `slot` right over ms.
final class Boxes {
  final Input2<int, double> push;
  final Input0 reset;

  Boxes({required this.push, required this.reset});

  Boxes.idle() : push = Input2.idle('push'), reset = const Input0.idle('reset');

  MotionInputs get inputs => inputsOf([push, reset]);
}

Boxes boxesWith<N>(MotionScene<N> scene) {
  final boxes = [
    for (var i = 0; i < 3; i++)
      scene.engine.element(scene.node('box $i'), const {'x': 0}),
  ];
  return Boxes(
    push: Input2('push', (int slot, double ms) {
      boxes[slot].run(
        easeTo,
        EaseToParams(to: const {'x': 100}, ms: ms, ease: Eases.linear),
      );
    }),
    reset: Input0('reset', () {
      for (final box in boxes) {
        box.run(easeTo, const EaseToParams(to: {'x': 0}, ms: 200));
      }
    }),
  );
}

MotionInputs boxes<N>(MotionScene<N> scene) => boxesWith(scene).inputs;

MotionReport run(List<Map<String, Object?>> burst) => checkMotion(
  boxes,
  parseMotionScript(
    jsonEncode({
      'bursts': [burst],
    }),
  ),
);

void main() {
  test(
    'typed inputs are called as functions, and listed by name for the check',
    () {
      final log = <String>[];
      final look = Input<double>('look', (x) => log.add('look $x'));
      final blink = Input0('blink', () => log.add('blink'));
      look(0.5);
      blink();
      expect(log, ['look 0.5', 'blink']);

      final map = inputsOf([look, blink]);
      expect(map.keys, ['look', 'blink']);
      Function.apply(map['look']!, [2.0]);
      Function.apply(map['blink']!, const []);
      expect(log, ['look 0.5', 'blink', 'look 2.0', 'blink']);
    },
  );

  test(
    'a check runs a typed motion, a JSON number turned into an int or a double',
    () {
      final report = run([
        {
          'call': 'push',
          'args': [1, 300],
        },
        {'call': 'reset', 'after': 400},
      ]);
      expect(report.errors, isEmpty, reason: '$report');
    },
  );

  test('an argument of the wrong type is reported, naming the input', () {
    final report = run([
      {
        'call': 'push',
        'args': [1.5, 300],
      },
    ]);
    expect(
      report.errors.first,
      contains('input "push" takes a int as argument 1'),
    );
  });

  test('two inputs with one name are an error', () {
    expect(
      () => inputsOf([Input0('go', () {}), Input<double>('go', (_) {})]),
      throwsArgumentError,
    );
  });

  test('an idle twin has the same names and does nothing', () {
    final idle = Boxes.idle();
    idle.push(0, 100);
    idle.reset();
    expect(idle.inputs.keys, ['push', 'reset']);
    expect(Function.apply(idle.inputs['push']!, [0.0, 1.0]), isNull);
  });
}
