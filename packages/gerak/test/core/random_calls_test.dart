import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

/// One call on a scene, made at [at]. A [still] call only changes how things move from here on, so
/// nothing may be drawn anywhere else in the instant it is made.
final class _Step {
  final double at;
  final String what;
  final bool still;
  final void Function(_Scene scene) call;
  const _Step(this.at, this.what, this.call, {this.still = true});

  @override
  String toString() => '$at $what';
}

final class _Scene {
  final ManualClock clock = ManualClock();
  late final CollectingWriter<String> writer = CollectingWriter(clock);
  final double history;
  late final Engine<String> engine = createEngine(
    clock: clock,
    writer: writer,
    history: history,
  );
  late final Recording<String> recording = record(engine);
  late final Value value = engine.value(0);
  late final Signal smooth = engine.smooth(value);
  late final PausableTime ambient = engine.pausableTime();
  late final List<Element<String>> elements = [
    for (final name in ['a', 'b', 'c'])
      engine.element(name, const {'x': 0, 'y': 0, 'scale': 1}),
  ];
  final List<Run<Object?>> runs = [];

  /// The elements a script made part way through, by name.
  final Map<String, Element<String>> spawned = {};

  _Scene({this.history = 0}) {
    recording;
    elements;
    smooth;
    ambient;
  }

  Map<String, Pose> poses() => {
    for (final element in engine.inspectAll()) element.node: element.pose,
  };
}

const _lanes = ['main', 'main', 'add', 'over'];

/// A call on an element that comes, goes or follows others, or on how all of them move.
_Step _life(math.Random random, double at, String name) {
  final x = random.nextDouble() * 600 - 300;
  final ms = 60 + random.nextDouble() * 840;
  final of = random.nextInt(3);
  return switch (random.nextInt(5)) {
    0 || 1 => _Step(at, 'spawn $name', (scene) {
      final made = scene.engine.element(name, {'x': x, 'opacity': 1});
      scene.spawned[name] = made;
      scene.runs.add(made.run(springTo, SpringToParams(to: {'x': -x})));
    }, still: false),
    2 => _Step(at, 'throw one spawned', (scene) {
      if (scene.spawned.isEmpty) return;
      scene.spawned.values.last.removeWith(
        throwOut,
        ThrowOutParams(vx: x, vy: -100, ms: ms),
      );
    }, still: false),
    3 => _Step(at, 'shadow $name', (scene) {
      scene.engine.derive(name, [
        scene.elements[of],
      ], (poses) => {'x': (poses.first['x'] ?? 0) + 5});
    }, still: false),
    _ => _Step(at, 'policy $of', (scene) {
      scene.engine.policy = of == 0 ? MotionPolicy.reduced : MotionPolicy.full;
    }, still: false),
  };
}

/// A script of calls made at random, the same for the same [seed]. With [life], elements also come
/// and go in it.
List<_Step> _script(int seed, {bool life = false}) {
  final random = math.Random(seed);
  double within(double low, double high) =>
      low + (high - low) * random.nextDouble();
  final steps = <_Step>[];
  var at = 0.0;
  for (var i = 0; i < 14; i += 1) {
    // Some calls come together, as from one tap; the others between frames.
    if (random.nextInt(4) > 0) at += within(1, 220);
    if (life && random.nextInt(5) == 0) {
      steps.add(_life(random, at, 'n$i'));
      continue;
    }
    final e = random.nextInt(3);
    final lane = _lanes[random.nextInt(_lanes.length)];
    final key = random.nextBool() ? 'x' : 'y';
    final to = within(-300, 300);
    final ms = within(60, 500);
    final later = random.nextInt(5) == 0 ? at + within(1, 200) : null;
    final onAmbient = random.nextInt(2) == 0;
    void run<P>(String name, Move<P> move, P params) {
      steps.add(
        _Step(
          at,
          '${'abc'[e]}.$name $key $lane${onAmbient ? ' on ambient' : ''}'
          '${later == null ? '' : ' at $later'}',
          (scene) => scene.runs.add(
            scene.elements[e].run(
              move,
              params,
              lane: lane,
              at: onAmbient ? null : later,
              time: onAmbient ? scene.ambient : null,
            ),
          ),
        ),
      );
    }

    switch (random.nextInt(16)) {
      case 0 || 1 || 2:
        run('springTo', springTo, SpringToParams(to: {key: to}));
      case 3:
        run('easeTo', easeTo, EaseToParams(to: {key: to}, ms: ms));
      case 4:
        run('arc', arc, ArcParams(to: {'x': to}, ms: ms, height: 40));
      case 5:
        run('kick', kick, KickParams(speed: {key: to * 4}));
      case 6:
        run('decay', decay, DecayParams(keys: [key]));
      case 7:
        run(
          'oscillate',
          oscillate,
          OscillateParams(by: {key: 20}, ms: ms * 3, phase: within(0, 1)),
        );
      case 8:
        run(
          'keyframes',
          keyframes,
          KeyframesParams(
            stops: [
              Keyframe(at: ms / 2, to: {key: to}),
              Keyframe(at: ms, to: {key: -to}),
            ],
          ),
        );
      case 9:
        steps.add(
          _Step(
            at,
            '${'abc'[e]}.release $lane',
            (scene) => scene.elements[e].release(lane, ms: ms),
          ),
        );
      case 10:
        final which = random.nextInt(1 << 20);
        steps.add(
          _Step(at, 'stop $which', (scene) {
            if (scene.runs.isEmpty) return;
            scene.runs[which % scene.runs.length].stop();
          }),
        );
      case 11:
        steps.add(_Step(at, 'value.set $to', (scene) => scene.value.set(to)));
      case 12:
        steps.add(
          _Step(
            at,
            'value.fling',
            (scene) => scene.value.flingTo(speed: to * 4),
          ),
        );
      case 13:
        steps.add(
          _Step(
            at,
            '${'abc'[e]}.onValue',
            (scene) => scene.runs.add(
              scene.elements[e].run<Pose Function(double)>(
                onValue,
                (t) => {key: t / 4},
                lane: 'value',
                time: scene.smooth,
              ),
            ),
            still: false,
          ),
        );
      case 14 when random.nextBool():
        final rate = within(0.1, 3);
        final over = random.nextBool() ? 0.0 : ms;
        steps.add(
          _Step(
            at,
            'rate $rate over $over',
            (scene) => scene.ambient.setRate(rate, ms: over),
          ),
        );
      case 14:
        final pause = random.nextBool();
        steps.add(
          _Step(
            at,
            pause ? 'pause' : 'resume',
            (scene) => pause ? scene.ambient.pause() : scene.ambient.resume(),
          ),
        );
      case 15:
        // An element follows only a later one, so none follows itself through a loop.
        final target = e + 1;
        if (target > 2) continue;
        steps.add(
          _Step(
            at,
            '${'abc'[e]}.follow',
            (scene) => scene.elements[e].run(
              follow,
              FollowParams(
                target: scene.elements[target],
                offset: const {},
                ms: ms,
                props: const ['x'],
              ),
              lane: 'follow',
              time: onAmbient ? scene.ambient : null,
            ),
            still: false,
          ),
        );
    }
  }
  return steps;
}

const _end = 4000.0;

/// Plays [steps] with a frame at each of [frames], and gives every pose at each time of [read].
Map<double, Map<String, Pose>> _play(
  List<_Step> steps,
  List<double> frames,
  Set<double> read,
) => _playOn(_Scene(), steps, frames, read);

Map<double, Map<String, Pose>> _playOn(
  _Scene scene,
  List<_Step> steps,
  List<double> frames,
  Set<double> read,
) {
  final poses = <double, Map<String, Pose>>{};
  final times = {...frames, for (final step in steps) step.at}.toList()..sort();
  final drawn = frames.toSet();
  var next = 0;
  for (final time in times) {
    drawn.contains(time) ? scene.clock.to(time) : scene.clock.set(time);
    while (next < steps.length && steps[next].at <= time) {
      steps[next].call(scene);
      next += 1;
    }
    if (read.contains(time)) poses[time] = scene.poses();
  }
  return poses;
}

List<double> _every(double ms) => [for (var t = 0.0; t <= _end; t += ms) t];

String? _difference(
  Map<String, Pose> a,
  Map<String, Pose> b, {
  double within = 1e-6,
}) {
  for (final MapEntry(key: node, value: pose) in a.entries) {
    for (final name in {...pose.keys, ...?b[node]?.keys}) {
      final one = pose[name] ?? identity(name);
      final other = b[node]?[name] ?? identity(name);
      if (!((one - other).abs() <= within)) {
        return '$node.$name is $one and $other';
      }
    }
  }
  return null;
}

/// Plays [steps], and three times on the way shows six moments of the past and goes on from the
/// last. Gives where a pose was not the one an engine that never rewound has at that time.
String? _rewound(List<_Step> steps, int seed) {
  const until = 2400.0;
  final frames = [for (var t = 0.0; t <= until; t += 16) t];
  final plain = _play(steps, frames, frames.toSet());
  final random = math.Random(seed);
  final scene = _Scene(history: 1500);
  final time = scene.engine.time();
  // What the script itself holds at each frame, which is the app's to put back.
  final held = <double, (int, Map<String, Element<String>>)>{};
  // The engine's own time at each frame, which adding and taking back may put a hair off it.
  final shown = <double, double>{};
  var from = -1.0;

  String? compare(double at, String doing) {
    final expected = plain[at]!;
    final poses = scene.poses();
    final found = expected.keys.length == poses.keys.length
        ? _difference(expected, poses, within: 1e-5)
        : 'the nodes are ${expected.keys} and ${poses.keys}';
    return found == null ? null : '$doing $at: $found';
  }

  String? play(double to) {
    final times = {
      ...frames,
      for (final step in steps) step.at,
    }.where((at) => at > from && at <= to).toList()..sort();
    for (final at in times) {
      final clock = scene.clock.now() + at - time.current;
      plain.containsKey(at) ? scene.clock.to(clock) : scene.clock.set(clock);
      for (final step in steps) {
        if (step.at > from && step.at <= at) step.call(scene);
      }
      from = at;
      if (!plain.containsKey(at)) continue;
      held[at] = (scene.runs.length, {...scene.spawned});
      shown[at] = time.current;
      final found = compare(at, 'playing');
      if (found != null) return found;
    }
    return null;
  }

  final turns = [for (var i = 0; i < 3; i += 1) 300.0 + random.nextInt(1900)]
    ..sort();
  for (final turn in turns) {
    final found = play(turn);
    if (found != null) return found;
    final now = time.current;
    final seen = [
      for (final at in frames)
        if (at <= now && at >= now - 1400) at,
    ];
    var to = now;
    for (var i = 0; i < 6; i += 1) {
      to = seen[random.nextInt(seen.length)];
      scene.clock.to(scene.clock.now() + 16);
      scene.engine.rewindTo(shown[to]!);
      final found = compare(to, 'from $now back at');
      if (found != null) return found;
    }
    scene.clock.set(scene.clock.now() + 40);
    scene.engine.resume();
    final (runs, spawned) = held[to]!;
    scene.runs.length = runs;
    scene.spawned
      ..clear()
      ..addAll(spawned);
    from = to;
  }
  return play(until);
}

void main() {
  /// Fails with the scripts, of [count], that [check] found something wrong in. Raise the count to
  /// search further, as after a change to the engine.
  void expectNone(
    String? Function(List<_Step> steps) check, {
    int count = 200,
    bool life = false,
  }) {
    final wrong = <String>[];
    for (var seed = 0; seed < count; seed += 1) {
      final steps = _script(seed, life: life);
      String? found;
      try {
        found = check(steps);
      } on Object catch (error) {
        found = 'threw $error';
      }
      if (found == null) continue;
      wrong.add('seed $seed: $found\n  ${steps.join('\n  ')}');
    }
    if (wrong.isNotEmpty) {
      fail('${wrong.length} of $count scripts:\n${wrong.take(4).join('\n')}');
    }
  }

  group('Random calls', () {
    test('draw the same poses at any frame rate', () {
      final read = _every(100).toSet();
      expectNone((steps) {
        final slow = _play(steps, _every(50), read);
        final fast = _play(steps, _every(10), read);
        for (final time in read) {
          final found = _difference(slow[time]!, fast[time]!);
          if (found != null) return 'at $time $found';
        }
        return null;
      });
    });

    test('draw the same poses when replayed', () {
      expectNone((steps) {
        final frames = _every(20);
        final live = _Scene();
        _playOn(live, steps, frames, const {});
        final clock = ManualClock();
        final again = CollectingWriter<String>(clock);
        replay(
          live.recording.calls,
          clock: clock,
          writer: again,
          times: frames,
        );
        for (final time in frames) {
          for (final node in ['a', 'b', 'c']) {
            final found = _difference(
              {node: live.writer.poseAt(node, time)!},
              {node: again.poseAt(node, time)!},
            );
            if (found != null) return 'at $time $found';
          }
        }
        return null;
      });
    });

    test('move nothing in the instant they are made', () {
      expectNone((steps) {
        final checked = [
          for (final step in steps)
            _Step(step.at, step.what, (scene) {
              final before = scene.poses();
              step.call(scene);
              if (!step.still) return;
              final found = _difference(before, scene.poses());
              if (found != null) throw StateError('$step moved: $found');
            }),
        ];
        _play(checked, _every(16), const {});
        return null;
      });
    });

    test('never jump between two frames', () {
      expectNone((steps) {
        Map<String, Pose>? last;
        final jumpy = {
          for (final step in steps)
            if (!step.still) step.at,
        };
        String? found;
        final frames = _every(1);
        final all = _play(steps, frames, frames.toSet());
        for (final MapEntry(key: time, value: poses) in all.entries) {
          final before = last;
          last = poses;
          if (before == null) continue;
          if (jumpy.any((at) => time >= at && time - at < 2)) continue;
          found = _difference(before, poses, within: 30);
          if (found != null) return 'at $time $found';
        }
        return null;
      }, count: 30);
    });

    test('draw the same poses when rewound and gone on from', () {
      expectNone((steps) => _rewound(steps, steps.length), life: true);
    });
  });
}
