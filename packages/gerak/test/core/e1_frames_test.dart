import 'package:gerak/gerak.dart';
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

const Pose rest = {'x': 0, 'y': 0, 'opacity': 1};
const double until = 1800;
final samples = [for (var i = 0; i <= until / 25; i += 1) i * 25.0];

List<double> seededGaps(int seed, double until) {
  var state = seed & 0xffffffff;
  double next() {
    state = (state * 1664525 + 1013904223) & 0xffffffff;
    return state / 4294967296;
  }

  final times = <double>[];
  for (double time = 0; time <= until; time += 1 + (next() * 40).floor()) {
    times.add(time);
  }
  return times;
}

/// Plays one fixed script on a fresh engine through the given frame times; returns poses at [samples].
List<Pose> session(List<double> frameTimes) {
  final b = bench();
  final node = Node('card');
  final el = b.engine.element(node, rest);
  el.lane('wobble', mode: LaneMode.add);
  el.lane('hover', mode: LaneMode.replace, order: 5);
  final travelRun = el.run(glide, const GlideParams({'x': 100}));
  final script = <double, void Function()>{
    120: () => travelRun.change(const GlideParams({'x': 40})),
    300: () => el.run(shake, const ShakeParams(10, 300), lane: 'wobble'),
    400: () => el.run(slide, const SlideParams({'y': 50}, 300), at: 520),
    700: () => el.run(hold, const <String, double>{
      'x': 60,
      'opacity': 0.5,
    }, lane: 'hover'),
    1000: () => el.release('hover', ms: 150),
    1300: () =>
        el.run(toss, const TossParams(vx: 50, vy: -100, g: 400, ms: 300)),
  };
  drive(b.clock, [...frameTimes, ...samples], script);
  return [
    for (final time in samples)
      {
        'x': read(b.writer, node, 'x', time, rest),
        'y': read(b.writer, node, 'y', time, rest),
        'opacity': read(b.writer, node, 'opacity', time, rest),
      },
  ];
}

void main() {
  group("E1: an element's pose depends only on the calls and their times", () {
    test('gives equal poses at the same times at 60 Hz, at 144 Hz and at random gaps', () {
      final at60 = session(frames(60, until));
      final at144 = session(frames(144, until));
      final random = session(seededGaps(7, until));

      expect(travel([for (final p in at60) p['x']!]), greaterThan(30));
      expect(travel([for (final p in at60) p['y']!]), greaterThan(30));
      expect(travel([for (final p in at60) p['opacity']!]), greaterThan(0.2));

      expect(at144, equals(at60));
      expect(random, equals(at60));
    });

    test('gives equal poses when calls land between frames, on values, weights and later starts', () {
      List<Pose> loose(List<double> frameTimes) {
        final b = looseBench();
        final node = Node('between');
        final el = b.engine.element(node, rest);
        final scrub = b.engine.value(0);
        final share = b.engine.value(1);
        el.lane('walk', mode: LaneMode.replace, order: 1, weightBy: share);
        el.lane('scrub', mode: LaneMode.add, order: 2);
        el.lane('hover', mode: LaneMode.replace, order: 3);
        final travelRun = el.run(glide, const GlideParams({'x': 100}));
        final script = <double, void Function()>{
          37.3: () => el.run(follow, 1000.0, lane: 'scrub', time: scrub),
          52.7: () => scrub.set(20),
          90.1: () => el.run(hold, const <String, double>{
            'x': 10,
            'y': 30,
          }, lane: 'walk'),
          133.9: () => share.set(0.4),
          201.5: () => el.run(
            glide,
            const GlideParams({'x': -20}),
            lane: 'hover',
            at: 260.5,
          ),
          262.1: () {
            scrub.set(40);
            share.set(0.7);
          },
          280.2: () => el.run(
            glide,
            const GlideParams({'x': 10}),
            lane: 'hover',
            at: 295.5,
          ),
          296.5: () => el.lane('walk', mode: LaneMode.add, order: 1),
          340.3: () => el.release('hover', ms: 100),
          420.9: () => travelRun.change(const GlideParams({'x': 50})),
          500.1: () => travelRun.stop(),
        };
        driveLoose(b.clock, [...frameTimes, ...samples], script);
        return [
          for (final time in samples)
            {
              'x': read(b.writer, node, 'x', time, rest),
              'y': read(b.writer, node, 'y', time, rest),
            },
        ];
      }

      final at60 = loose(frames(60, until));
      final at144 = loose(frames(144, until));
      final random = loose(seededGaps(11, until));
      final extra = loose([...frames(60, until), 261, 296]);

      expect(travel([for (final p in at60) p['x']!]), greaterThan(30));
      expect(travel([for (final p in at60) p['y']!]), greaterThan(10));
      expect(at144, equals(at60));
      expect(random, equals(at60));
      expect(extra, equals(at60));
    });
  });
}
