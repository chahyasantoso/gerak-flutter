// The pure Dart examples in doc/guide.md, run as written (with test nodes in place of widgets), so
// the guide stays true.
import 'dart:convert';
import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/rig.dart';
import 'package:gerak/theater.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

MotionInputs jar<N>(MotionScene<N> scene) {
  final engine = scene.engine;
  var count = 0;
  return {
    'add': () {
      final cookie = engine.element(scene.node('cookie'), const {'y': -200});
      cookie.run(
        springTo,
        SpringToParams(to: {'y': 0, 'x': (count++ % 5) * 40.0}),
      );
    },
  };
}

void main() {
  late ManualClock clock;
  late CollectingWriter<String> writer;
  late Engine<String> engine;

  setUp(() {
    clock = ManualClock();
    writer = CollectingWriter<String>(clock);
    engine = createEngine<String>(clock: clock, writer: writer);
  });

  test('elements, runs and lanes', () {
    final card = engine.element('card', const {'x': 0, 'y': 0, 'opacity': 1});
    final run = card.run(springTo, const SpringToParams(to: {'x': 120}));
    clock.step(100);
    run.change(const SpringToParams(to: {'x': 60}));
    clock.step(100);
    run.stop();
    card.lane('hover', mode: LaneMode.replace, order: 2);
    card.run(springTo, const SpringToParams(to: {'scale': 1.1}), lane: 'hover');
    card.release('hover', ms: 200);
    card.run(
      oscillate,
      const OscillateParams(by: {'rotate': 4}, ms: 1200),
      lane: 'wobble',
    );
    final sway = Move<double>(
      (t, start, amp, world) => {'rotate': amp * math.sin(t / 200)},
      name: 'sway',
    );
    card.run(sway, 4.0, lane: 'sway');
    clock.step(16);
    expect(card.runs().map((r) => r.move), containsAll(['sway', 'oscillate']));
    card.removeWith(throwOut, const ThrowOutParams(vx: 200, vy: -500, ms: 600));
    for (var i = 0; i < 50; i++) {
      clock.step(16);
    }
    expect(writer.detached.map((d) => d.node), contains('card'));
  });

  test('values', () {
    final card = engine.element('card', const {'rotateY': 0});
    final drag = engine.value(0);
    final smooth = engine.smooth(drag, stiffness: 90, damping: 18);
    card.run(
      Move<void>((t, _, _, _) => {'rotateY': t * 20}),
      null,
      lane: 'tilt',
      time: smooth,
    );
    drag.set(0.5);
    for (var i = 0; i < 120; i++) {
      clock.step(16);
    }
    expect(writer.writes.last.pose['rotateY'], closeTo(10, 0.01));
  });

  test('stagger, keyframes and path', () {
    for (var i = 0; i < 4; i++) {
      final letter = engine.element('l$i', const {'y': -40, 'opacity': 0});
      letter.run(
        springTo,
        const SpringToParams(to: {'y': 0, 'opacity': 1}),
        at: engine.time().current + stagger(i, 4, each: 40),
      );
    }
    final ball = engine.element('ball', const {'x': 0, 'y': 0});
    ball.run(
      keyframes,
      const KeyframesParams(
        stops: [
          Keyframe(at: 0, to: {'x': 0}),
          Keyframe(at: 300, to: {'x': 100}),
          Keyframe(at: 600, to: {'x': 40}),
        ],
        smooth: SmoothEnd.rest,
      ),
    );
    ball.run(
      along,
      AlongParams(path: path('M 0 0 C 40 -80 120 -80 160 0'), ms: 500),
      lane: 'path',
    );
    clock.step(1000);
    expect(seeded(7)(), seeded(7)());
  });

  test('rig', () {
    final body = engine.element('body', const {'x': 0, 'y': 0});
    final joints = rig<String>(
      engine,
      body,
      const RigSpec(
        joints: [
          Joint(name: 'thigh', length: 40, rest: 90),
          Joint(name: 'shin', parent: 'thigh', length: 40, rest: 90),
        ],
        ik: TwoBoneIk(
          upper: 'thigh',
          lower: 'shin',
          target: IkPoint(30, 70),
          bend: Bend.ccw,
        ),
      ),
      (joint) => joint,
    );
    clock.step(16);
    expect(joints.keys, ['thigh', 'shin']);
  });

  test('timeline', () {
    final timeline = createTimeline<String>(
      clock: clock,
      writer: writer,
      ms: 4800,
      loop: true,
      build: (engine) {
        final title = engine.element('title', const {'scale': 0});
        title.run(springTo, const SpringToParams(to: {'scale': 1}), at: 300);
      },
      label: (node) => node,
    );
    timeline.seek(2000);
    expect(timeline.poses()['title#1']!['scale'], closeTo(1, 0.01));
    timeline.dispose();
  });

  test('the motion check', () {
    final report = checkMotion(
      jar,
      parseMotionScript(
        jsonEncode({
          'bursts': [
            [
              {'call': 'add'},
              {'call': 'add', 'after': 80},
            ],
            [
              {'probe': 'after add'},
            ],
          ],
          'settle': 3000,
        }),
      ),
    );
    expect(report.clean, isTrue, reason: '${report.toJson()}');
  });

  test('rewind', () {
    engine = createEngine<String>(clock: clock, writer: writer, history: 5000);
    const frameMs = 16.0;
    final box = engine.element('box', const {'x': 0})
      ..run(springTo, const SpringToParams(to: {'x': 50}));
    clock.step(200);
    final then = box.inspect().pose['x']!;
    // The first step of the loop is the last ms it goes forwards.
    clock.step(304);
    for (var i = 0; i < 10; i += 1) {
      clock.step(frameMs);
      engine.rewindTo(engine.time().current - 2 * frameMs);
    }
    expect(engine.time().current, closeTo(200, 1e-9));
    expect(box.inspect().pose['x'], closeTo(then, 1e-9));
    engine.resume();
    clock.step(100);
    expect(engine.time().current, closeTo(300, 1e-9));
  });

  test('slow motion', () {
    final ambient = engine.pausableTime()..setRate(0.25, ms: 200);
    clock
      ..step(200)
      ..step(100);
    expect(ambient.rate, 0.25);
    expect(ambient.current, closeTo(125 + 25, 1e-9));
    final box = engine.element('box', const {'x': 0})
      ..run(carrySpeed(easeTo), const EaseToParams(to: {'x': 50}, ms: 300));
    clock.step(400);
    expect(box.inspect().pose['x'], 50);
  });

  test('record and replay', () {
    final recording = record(engine);
    engine
        .element('box', const {'x': 0})
        .run(springTo, const SpringToParams(to: {'x': 50}));
    clock.step(200);
    recording.stop();
    final replayClock = ManualClock();
    final again = CollectingWriter<String>(replayClock);
    replay(recording.calls, clock: replayClock, writer: again, times: [200]);
    expect(again.writes.last.pose['x'], writer.writes.last.pose['x']);
  });

  test('screens with states', () {
    final roles = [
      Role<String, Never>(
        'parcel',
        at: (s) => switch (s) {
          'packing' => const {'x': -60},
          'onItsWay' => const {'x': 0},
          _ => const {'x': 60},
        },
        go: (_, _) => Go.settle,
      ),
      Role<String, Never>(
        'receipt',
        at: (s) => switch (s) {
          'packing' => const {'y': -40, 'opacity': 1},
          _ => null,
        },
        leaves: (_, _) => const Off({'y': 60, 'opacity': 0}, Glide(240)),
      ),
    ];
    expect(
      checkStates(
        states: const ['packing', 'onItsWay', 'delivered'],
        roles: (_) => roles,
      ),
      isEmpty,
    );
  });
}
