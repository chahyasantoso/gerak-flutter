import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

void main() {
  group('carrySpeed', () {
    /// The x speed of a card sent right, just before and just after [then] sends it on.
    (double, double) turned(void Function(Element<Node> card) then) {
      final b = bench();
      final card = b.engine.element(Node('card'), const {'x': 0, 'y': 0})
        ..springTo({'x': 1000});
      double x() => card.inspect().pose['x']!;
      b.clock.to(99);
      final earlier = x();
      b.clock.to(100);
      final now = x();
      then(card);
      expect(x(), closeTo(now, 1e-9));
      b.clock.to(100.1);
      return ((now - earlier) * 1000, (x() - now) * 10000);
    }

    const back = EaseToParams(to: {'x': 0}, ms: 400);

    test('has easeTo leave at the speed the element had', () {
      final (before, after) = turned((card) => card.run(easeTo, back));
      expect(before, greaterThan(1000));
      expect(after.abs(), lessThan(10));

      final (_, carried) = turned((card) => card.run(carrySpeed(easeTo), back));
      expect(carried, closeTo(before, before * 0.02));
    });

    test('has keyframes and along leave at the speed the element had', () {
      final smooth = KeyframesParams(
        smooth: SmoothEnd.rest,
        stops: const [
          Keyframe(at: 500, to: {'x': 0}),
        ],
      );
      final (before, after) = turned(
        (card) => card.run(carrySpeed(keyframes), smooth),
      );
      expect(after, closeTo(before, before * 0.02));

      // The path goes straight down, so all of its x is what was left over.
      final down = AlongParams(path: path('M0 0 L0 100'), ms: 500);
      final (_, along_) = turned((card) => card.run(carrySpeed(along), down));
      expect(along_, closeTo(before, before * 0.02));
    });

    test('lands where and when the move does', () {
      final b = bench();
      final card = b.engine.element(Node('card'), const {'x': 0})
        ..springTo({'x': 1000});
      b.clock.to(100);
      // Shorter than the time the speed takes to die away.
      final run = card.run(
        carrySpeed(easeTo),
        const EaseToParams(to: {'x': 40}, ms: 200),
      );
      expect(run.lands, 300);
      b.clock.to(299.99);
      expect(card.inspect().pose['x'], closeTo(40, 0.1));
      b.clock.to(300);
      expect(card.inspect().pose['x'], 40);
    });

    test('changes nothing from rest or under reduced motion', () {
      const start = Start(
        at: 0,
        pose: {'x': 0},
        speed: {'x': 900},
        mode: LaneMode.replace,
        calm: true,
      );
      const world = _NoWorld();
      const params = EaseToParams(to: {'x': 40}, ms: 200);
      expect(
        carrySpeed(easeTo)(50, start, params, world),
        easeTo(50, start, params, world),
      );
    });

    test('refuses a move that ends early without telling when it lands', () {
      final brief = Move<void>((t, _, _, _) => t < 50 ? {'x': t} : null);
      const start = Start(
        at: 0,
        pose: {'x': 0},
        speed: {'x': 0},
        mode: LaneMode.replace,
      );
      final carried = carrySpeed(brief, ms: 100);
      expect(
        () => carried(60, start, null, const _NoWorld()),
        throwsRangeError,
      );
      expect(carried(120, start, null, const _NoWorld()), isNull);
      expect(() => carrySpeed(easeTo, ms: 0), throwsRangeError);
    });
  });

  group('Run.lands', () {
    test('tells when keyframes and along land, so a cue waits for them', () {
      final b = bench();
      final card = b.engine.element(Node('card'), const {'x': 0, 'y': 0});
      final cues = <(String, double)>[];
      b.engine.onCue((cue) => cues.add((cue.name, cue.at)));
      final hop = card.run(
        keyframes,
        const KeyframesParams(
          stops: [
            Keyframe(at: 100, to: {'y': -40}),
            Keyframe(at: 300, to: {'y': 0}),
          ],
        ),
      );
      expect(hop.lands, 300);
      final glide = card.run(
        along,
        AlongParams(path: path('M0 0 L80 0'), ms: 200),
        lane: 'glide',
      );
      expect(glide.lands, 200);
      b.engine
        ..cue('hop', run: hop)
        ..cue('glide', run: glide);
      for (var t = 50.0; t <= 400; t += 50) {
        b.clock.to(t);
      }
      expect(cues, [('glide', 200.0), ('hop', 300.0)]);
    });
  });

  group('A loop under reduced motion', () {
    test('lets the engine rest, and plays again when motion is back', () {
      final b = bench();
      final lamp = b.engine.element(Node('lamp'), const {'y': 0})
        ..run(loop(easeTo, ms: 500), const EaseToParams(to: {'y': 9}, ms: 300));
      b.clock.to(100);
      b.engine.policy = MotionPolicy.reduced;
      for (var i = 0; i < 5; i += 1) {
        b.clock.step(16);
      }
      expect(b.engine.stats().awakeElements, 0);
      expect(b.clock.pending(), isFalse);
      expect(lamp.runs().single.state, RunStatus.running);

      b.engine.policy = MotionPolicy.full;
      final held = lamp.inspect().pose['y'];
      b.clock.step(16);
      b.clock.step(100);
      expect(lamp.inspect().pose['y'], isNot(held));
      expect(b.clock.pending(), isTrue);
    });
  });
}

final class _NoWorld implements World {
  const _NoWorld();

  @override
  Pose poseOf(Identified element, double time) => const {};
}
