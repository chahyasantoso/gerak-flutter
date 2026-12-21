import 'dart:convert';

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/rig.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

import 'motion_fixtures.dart';

MotionReport run(Motion motion, Map<String, Object?> script) =>
    checkMotion(motion, parseMotionScript(jsonEncode(script)));

bool anyStarts(List<String> lines, String start) =>
    lines.any((line) => line.startsWith(start));

void main() {
  test('idleInputs gives the same keys, each doing nothing', () {
    var called = 0;
    final MotionInputs awake = {
      'wave': (double speed) => called += 1,
      'look': (double x, double y) => called += 1,
      'blink': () => called += 1,
    };
    final asleep = idleInputs(awake);
    expect(asleep.keys, awake.keys);
    (asleep['wave']! as void Function(double))(2);
    (asleep['look']! as void Function(double, double))(1, 2);
    (asleep['blink']! as void Function())();
    expect(Function.apply(asleep['look']!, [1.0, 2.0]), isNull);
    expect(called, 0);
  });

  group('parseMotionScript', () {
    test('parses valid scripts with defaults and rejects invalid ones', () {
      final parsed = parseMotionScript(
        jsonEncode({
          'bursts': [
            [
              {'call': 'go'},
              {'sweep': 'scroll', 'from': 0, 'to': 100, 'ms': 500},
              {'probe': 'mid', 'after': 50},
            ],
          ],
          'limits': {
            'box': {
              'position': 10,
              'steps': ['z'],
            },
          },
        }),
      );
      expect(parsed.settle, 3000);
      expect(parsed.bursts[0], hasLength(3));
      expect(parsed.bursts[0][1], isA<SweepStep>());
      expect(parsed.limits!['box']!.groups['position'], 10);
      expect(parsed.limits!['box']!.steps, ['z']);
      expect(() => parseMotionScript('{'), throwsFormatException);
      expect(
        () => parseMotionScript(
          jsonEncode({
            'bursts': [
              [<String, Object?>{}],
            ],
          }),
        ),
        throwsFormatException,
      );
      expect(
        () => parseMotionScript(
          jsonEncode({
            'bursts': [
              [
                {'call': 'a', 'probe': 'b'},
              ],
            ],
          }),
        ),
        throwsFormatException,
      );
      expect(
        () => parseMotionScript(
          jsonEncode({
            'bursts': <Object?>[],
            'limits': {
              'box': {
                'steps': [1],
              },
            },
          }),
        ),
        throwsFormatException,
      );
    });
  });

  test(
    'matches closed-form poses at a probe and numbers repeated node names',
    () {
      final report = run(closedForm, {
        'bursts': [
          [
            {'call': 'go'},
            {'probe': 'halfway', 'after': 500},
          ],
        ],
      });
      expect(report.clean, isTrue, reason: '$report');
      expect(report.probes['halfway']!['box']!['x'], closeTo(50, 1e-6));
      expect(report.probes['halfway']!['box#2']!['x'], 10);
    },
  );

  test('a probe lists each element\'s held runs', () {
    final report = run(closedForm, {
      'bursts': [
        [
          {'call': 'go'},
          {'probe': 'halfway', 'after': 500},
        ],
      ],
    });
    final runs = report.runs['halfway']!['box']!;
    expect(runs, hasLength(1));
    expect(runs.single.lane, 'main');
    expect(runs.single.at, 0);
    expect(runs.single.state, RunStatus.running);
    expect(report.runs['halfway']!['box#2'], isEmpty);
  });

  test('slots assigned by call order are clean; slots assigned on landing settle off', () {
    final script = {
      'bursts': [
        [
          {
            'call': 'add',
            'args': [400],
          },
          {
            'call': 'add',
            'args': [100],
            'after': 50,
          },
        ],
      ],
    };
    final clean = run(slotClean, script);
    expect(clean.clean, isTrue, reason: '$clean');
    expect(clean.settledOff, isEmpty);

    final broken = run(slotLanding, script);
    expect(broken.clean, isFalse);
    expect(broken.settledOff, isNotEmpty);
  });

  test('finds random numbers, the wall clock and frame counting as half-rate differences', () {
    final script = {
      'bursts': [
        [
          {'call': 'go'},
        ],
      ],
    };
    for (final motion in <Motion>[randomBug, wallClockBug, frameCounterBug]) {
      final report = run(motion, script);
      expect(report.clean, isFalse);
      expect(report.frameRate, isNotEmpty);
    }
  });

  test('reports an input that throws, an unknown input and a limit naming no element', () {
    final report = run(throwingInput, {
      'bursts': [
        [
          {'call': 'boom'},
          {'call': 'missing'},
        ],
      ],
      'limits': {
        'ghost': {'position': 5},
      },
    });
    expect(report.clean, isFalse);
    expect(report.errors, contains('input "boom": kaboom'));
    expect(report.errors.any((line) => line.contains('"missing"')), isTrue);

    final ghost = run(throwingInput, {
      'bursts': [<Object?>[]],
      'limits': {
        'ghost': {'position': 5},
      },
    });
    expect(ghost.errors, [
      'limits names "ghost", which matched no element in any pass',
    ]);
  });

  test('reports a motion function that throws while building', () {
    MotionInputs broken<N>(MotionScene<N> scene) =>
        throw ArgumentError('no scene here');
    final report = run(broken, {
      'bursts': [<Object?>[]],
    });
    expect(report.errors, ['motion: no scene here']);
  });

  test('caps waits at settle for endless motion and lists it as still moving without failing', () {
    final report = run(endless, {
      'bursts': [
        [
          {'call': 'start'},
        ],
      ],
      'settle': 200,
    });
    expect(report.clean, isTrue, reason: '$report');
    expect(report.stillMoving, contains('box'));

    final nudged = run(endless, {
      'bursts': [
        [
          {'call': 'start'},
          {'call': 'nudge', 'after': 50},
        ],
      ],
      'settle': 200,
    });
    expect(nudged.settledOff, isEmpty);
    expect(nudged.stillMoving, contains('box'));
  });

  group('hidden snaps, declared steps and 3D turns', () {
    test(
      'ignores hidden snaps, flags visible ones and respects declared steps',
      () {
        final hidden = run(snaps, {
          'bursts': [
            [
              {'call': 'hiddenSnap', 'after': 50},
            ],
          ],
        });
        expect(hidden.jumps, isEmpty);

        final visible = run(snaps, {
          'bursts': [
            [
              {'call': 'visibleSnap', 'after': 50},
            ],
          ],
        });
        expect(visible.clean, isFalse);
        expect(anyStarts(visible.jumps, 'visible position jumps'), isTrue);

        final declared = run(snaps, {
          'bursts': [
            [
              {'call': 'stepSnap', 'after': 50},
            ],
          ],
          'limits': {
            'stepped': {
              'steps': ['z'],
            },
          },
        });
        expect(declared.jumps, isEmpty);
      },
    );

    test('a smooth 175 to 185 rotate across the seam is smooth, a 90 degree snap is a jump', () {
      final smooth = run(snaps, {
        'bursts': [
          [
            {'call': 'wrapRotate', 'after': 50},
          ],
        ],
      });
      expect(smooth.jumps, isEmpty);

      final snapped = run(snaps, {
        'bursts': [
          [
            {'call': 'wrapRotate', 'after': 50},
            {'call': 'snapRotate', 'after': 250},
          ],
        ],
      });
      expect(snapped.clean, isFalse);
      expect(anyStarts(snapped.jumps, 'spinner turn jumps'), isTrue);
    });
  });

  group('stepped runs', () {
    test('a stepped bob on y at 8 fps is clean without limits.steps', () {
      final report = run(steppedKite, {
        'bursts': [
          [
            {'call': 'start'},
          ],
        ],
        'settle': 1500,
      });
      expect(report.jumps, isEmpty);
      expect(report.clean, isTrue, reason: '$report');
    });

    test('still reports an off-grid jump of the stepped key y', () {
      final report = run(steppedKite, {
        'bursts': [
          [
            {'call': 'start'},
            {'call': 'offGridJumpY', 'after': 300},
          ],
        ],
        'settle': 1000,
      });
      expect(report.clean, isFalse);
      expect(anyStarts(report.jumps, 'kite position jumps'), isTrue);
    });

    test('still reports a jump of an unstepped key x on a grid tick', () {
      final report = run(steppedKite, {
        'bursts': [
          [
            {'call': 'start'},
            {'call': 'gridJumpX', 'after': 250},
          ],
        ],
        'settle': 1000,
      });
      expect(report.clean, isFalse);
      expect(anyStarts(report.jumps, 'kite position jumps'), isTrue);
    });
  });

  group('jump and cut', () {
    Map<String, Object?> script(String call) => {
      'bursts': [
        [
          {'call': call, 'after': 50},
        ],
      ],
      'settle': 200,
    };

    test(
      'a jump-set value moving an element 500 px in one tick is not a jump',
      () {
        final report = run(jumpCut, script('jumpSlider'));
        expect(report.jumps, isEmpty);
        expect(report.clean, isTrue, reason: '$report');
      },
    );

    test('an unmarked element jumping in the same tick as a jump set is', () {
      final report = run(jumpCut, script('jumpBoth'));
      expect(report.clean, isFalse);
      expect(anyStarts(report.jumps, 'bystander position jumps'), isTrue);
      expect(anyStarts(report.jumps, 'slider'), isFalse);
    });

    test('an element marked with cut() is not', () {
      final report = run(jumpCut, script('cutElement'));
      expect(report.jumps, isEmpty);
      expect(report.clean, isTrue, reason: '$report');
    });
  });

  group('derived elements of stepped inputs', () {
    MotionReport go(
      String call, {
      double settle = 1500,
      Object? limits,
      String? then,
      double after = 0,
    }) => run(derivedStepped, {
      'bursts': [
        [
          {'call': call},
          if (then != null) {'call': then, 'after': after},
        ],
      ],
      'settle': settle,
      'limits': ?limits,
    });

    test(
      'a derive of an 8 fps stepped input, and a derive of that, are clean',
      () {
        final report = go('start8');
        expect(report.jumps, isEmpty);
        expect(report.clean, isTrue, reason: '$report');
      },
    );

    test('still reports a planted off-grid jump on a derived element', () {
      final report = go(
        'start8',
        settle: 1000,
        then: 'offGridJumpChild',
        after: 300,
      );
      expect(report.clean, isFalse);
      expect(anyStarts(report.jumps, 'child position jumps'), isTrue);
    });

    test('a derive of two stepped inputs at 8 and 12 fps is clean', () {
      final report = go('startBoth');
      expect(report.jumps, isEmpty);
      expect(report.clean, isTrue, reason: '$report');
    });

    test(
      'reports a jump the derive function adds where its input moves smoothly',
      () {
        final report = go('flipSmooth');
        expect(report.clean, isFalse);
        expect(anyStarts(report.jumps, 'flip position jumps'), isTrue);
        expect(anyStarts(report.jumps, 'smooth '), isFalse);
      },
    );

    test(
      "does not judge a derived element across its input's declared step",
      () {
        final report = go(
          'switchInput',
          settle: 500,
          limits: {
            'switcher': {
              'steps': ['x'],
            },
          },
        );
        expect(report.jumps, isEmpty);
        expect(report.clean, isTrue, reason: '$report');
      },
    );

    test('judges smooth steps across a stepped input as one list', () {
      final report = go('pairRun');
      expect(report.jumps.where((line) => line.startsWith('pair ')), isEmpty);
    });
  });

  group('a step under its key group\'s floor is not a jump by default', () {
    List<Pose> poses(String key, List<double> values) => [
      for (final value in values) {key: value},
    ];
    List<int> jumpsOf(List<Pose> poses, String group, [double? limit]) =>
        jumpsIn(buildMotionJumpSteps(poses, group, limit: limit));

    test('a 0.004 opacity step is left alone and a 0.3 one is found', () {
      expect(
        jumpsOf(
          poses('opacity', [0.5, 0.5, 0.5, 0.504, 0.504, 0.504]),
          'opacity',
        ),
        isEmpty,
      );
      expect(jumpsOf(poses('opacity', [0, 0, 0, 0.3, 0.3, 0.3]), 'opacity'), [
        2,
      ]);
    });

    test('a 0.004 scale step is left alone and a 0.2 one is found', () {
      expect(
        jumpsOf(poses('scale', [1, 1, 1, 1.004, 1.004]), 'scale'),
        isEmpty,
      );
      expect(jumpsOf(poses('scale', [1, 1, 1, 1.2, 1.2]), 'scale'), [2]);
    });

    test('a limits entry is used as given, below the floor too', () {
      expect(
        jumpsOf(
          poses('opacity', [0.5, 0.5, 0.5, 0.504, 0.504, 0.504]),
          'opacity',
          0.001,
        ),
        [2],
      );
    });
  });

  test('two taps on a kick in an add lane settle at neutral and are clean', () {
    final report = run(pillKick, {
      'bursts': [
        [
          {'call': 'tap'},
          {'call': 'tap', 'after': 120},
        ],
      ],
    });
    expect(report.settledOff, isEmpty);
    expect(report.jumps, isEmpty);
    expect(report.clean, isTrue, reason: '$report');
  });

  test('a sweep calls its input every 1/60 s with the value going from `from` to `to`', () {
    final seen = <double>[];
    MotionInputs slider<N>(MotionScene<N> scene) {
      final box = scene.engine.element(scene.node('box'), {'x': 0.0});
      return {
        'scroll': (double x) {
          seen.add(x);
          box.run(
            easeTo,
            EaseToParams(to: {'x': x}, ms: 50, ease: Eases.linear),
          );
        },
      };
    }

    final report = run(slider, {
      'bursts': [
        [
          {'sweep': 'scroll', 'from': 0, 'to': 100, 'ms': 500},
        ],
      ],
    });
    expect(report.clean, isTrue, reason: '$report');
    // 30 calls per pass, three passes.
    expect(seen, hasLength(90));
    expect(seen.first, closeTo(100 / 30, 1e-9));
    expect(seen[29], 100);
  });

  test('a rig in a motion is checked cleanly and its joints are probed', () {
    MotionInputs arm<N>(MotionScene<N> scene) {
      final driver = scene.engine.element(scene.node('driver'), {
        'x': 0.0,
        'y': 0.0,
        'rotate': 0.0,
        'shoulder': 0.0,
        'elbow': 0.0,
      });
      rig(
        scene.engine,
        driver,
        RigSpec<N>(
          joints: const [
            Joint(name: 'shoulder', length: 40, rest: 0),
            Joint(name: 'elbow', parent: 'shoulder', length: 30, rest: 20),
          ],
        ),
        scene.node,
      );
      return {
        'wave': () => driver.run(
          easeTo,
          const EaseToParams(to: {'shoulder': 45, 'elbow': -30}, ms: 300),
        ),
      };
    }

    final report = run(arm, {
      'bursts': [
        [
          {'call': 'wave', 'after': 0},
          {'probe': 'mid', 'after': 150},
        ],
      ],
      'settle': 400,
    });
    expect(report.clean, isTrue, reason: '$report');
    expect(report.probes['mid']!['shoulder'], isNotNull);
    expect(report.probes['mid']!['elbow'], isNotNull);
  });
}
