import 'package:gerak/gerak.dart';
import 'package:test/test.dart';

import '../support/bench.dart';
import '../support/fixtures.dart';

const Pose rest = {'x': 0, 'y': 0};
const Pose offset = {'x': 30, 'y': -10};
const Pose followerRest = {'x': 30, 'y': -10};
const Pose zero = {'x': 0, 'y': 0};

void main() {
  group(
    'E12: poseOf is what an element shows, and a follower stays on its leader',
    () {
      test('poseOf gives the pose the writer was given at that time', () {
        final b = bench();
        final leaderNode = Node('leader');
        final spyNode = Node('spy');
        final leader = b.engine.element(leaderNode, rest);
        leader.run(glide, const GlideParams({'x': 80, 'y': 20}));
        final seen = <(double, Pose)>[];
        final spy = Move<Object?>((t, start, _, world) {
          seen.add((start.at + t, world.poseOf(leader, start.at + t)));
          return {'x': 0};
        });
        b.engine.element(spyNode, const {'x': 0}).run(spy, null);
        drive(b.clock, everyMs(1, 400));

        final sampled = seen
            .where((entry) => entry.$1 % 50 == 0 && entry.$1 > 0)
            .toList();
        expect(sampled.length, greaterThan(5));
        expect(read(b.writer, leaderNode, 'x', 400, rest), greaterThan(40));
        for (final (time, pose) in sampled) {
          expect(pose, equals(b.writer.poseAt(leaderNode, time)));
        }
      });

      test('a follower sits exactly on its leader plus offset, through a re-aim, with no step', () {
        final b = bench();
        final leaderNode = Node('paddle');
        final followerNode = Node('ball');
        final leader = b.engine.element(leaderNode, rest);
        final follower = b.engine.element(followerNode, followerRest);
        leader.run(glide, const GlideParams({'x': 80, 'y': 20}));
        follower.run(shadow, ShadowParams(leader, offset));
        final ms = everyMs(0, 1200);
        drive(b.clock, ms, {
          300: () => leader.run(glide, const GlideParams({'x': -40, 'y': 50})),
        });

        expect(read(b.writer, leaderNode, 'x', 290, rest), greaterThan(30));
        for (final time in ms.where((t) => t % 25 == 0)) {
          expect(
            read(b.writer, followerNode, 'x', time, followerRest),
            read(b.writer, leaderNode, 'x', time, rest) + 30,
          );
          expect(
            read(b.writer, followerNode, 'y', time, followerRest),
            read(b.writer, leaderNode, 'y', time, rest) - 10,
          );
        }
        expect(
          largestStep(track(b.writer, followerNode, 'x', ms, followerRest)),
          lessThan(0.5),
        );
      });

      test(
        'gives equal poses whether or not frames fall between the calls',
        () {
          List<Pose> session(List<double> frameTimes) {
            final b = looseBench();
            final leaderNode = Node('leader');
            final followerNode = Node('follower');
            final leader = b.engine.element(leaderNode, rest);
            final follower = b.engine.element(followerNode, followerRest);
            final travel = leader.run(glide, const GlideParams({'x': 60}));
            driveLoose(b.clock, frameTimes, {
              40.2: () => follower.run(
                carry,
                ShadowParams(leader, offset, 300),
                at: 120.5,
              ),
              130.7: () => travel.change(const GlideParams({'x': -20})),
              200.3: () =>
                  leader.run(hold, <String, double>{'y': 15}, lane: 'lift'),
            });
            return [
              for (final time in [100.0, 200.0, 300.0, 400.0, 600.0, 900.0])
                {
                  'x': read(b.writer, followerNode, 'x', time, followerRest),
                  'y': read(b.writer, followerNode, 'y', time, followerRest),
                },
            ];
          }

          final samples = [100.0, 200.0, 300.0, 400.0, 600.0, 900.0];
          final plain = session([...frames(60, 900), ...samples]);
          final extra = session([
            ...frames(60, 900),
            ...samples,
            121,
            131,
            201,
            421,
          ]);

          expect(plain[2]['y'], 5);
          expect(extra, equals(plain));
        },
      );

      test('rests a finished follower at the same pose at any frame rate', () {
        Pose? restAt(List<double> frameTimes) {
          final b = bench();
          final leaderNode = Node('leader');
          final followerNode = Node('follower');
          final leader = b.engine.element(leaderNode, rest);
          final follower = b.engine.element(followerNode, followerRest);
          leader.run(glide, const GlideParams({'x': 90}));
          follower.run(carry, ShadowParams(leader, offset, 333.3));
          drive(b.clock, frameTimes);
          return b.writer.poseAt(followerNode, 2000);
        }

        final at60 = restAt(frames(60, 2000));
        final at144 = restAt(frames(144, 2000));

        expect(at60?['x'], greaterThan(50));
        expect(at144, equals(at60));
      });

      test('rests a finished follower the same when its leader changes between frames', () {
        Pose? restAt(List<double> frameTimes) {
          final b = looseBench();
          final leaderNode = Node('leader');
          final followerNode = Node('follower');
          final leader = b.engine.element(leaderNode, rest);
          final follower = b.engine.element(followerNode, followerRest);
          final travel = leader.run(glide, const GlideParams({'x': 90}));
          follower.run(carry, ShadowParams(leader, offset, 340));
          driveLoose(b.clock, frameTimes, {
            345.5: () => travel.change(const GlideParams({'x': -60})),
          });
          return b.writer.poseAt(followerNode, 1000);
        }

        final plain = restAt(frames(60, 1000));
        final early = restAt([...frames(60, 1000), 341]);

        expect(plain?['x'], greaterThan(50));
        expect(plain, equals(early));
      });

      test(
        'refuses a follow loop from run, and leaves the earlier runs moving',
        () {
          final b = bench();
          final aNode = Node('a');
          final bNode = Node('b');
          final a = b.engine.element(aNode, rest);
          final other = b.engine.element(bNode, rest);
          other.run(glide, const GlideParams({'x': 50}));
          a.run(shadow, ShadowParams(other, zero));

          expect(
            () => other.run(shadow, ShadowParams(a, zero)),
            throwsRangeError,
          );
          drive(b.clock, everyMs(0, 300));
          expect(read(b.writer, bNode, 'x', 300, rest), greaterThan(20));
          expect(
            read(b.writer, aNode, 'x', 300, rest),
            read(b.writer, bNode, 'x', 300, rest),
          );
        },
      );

      test('throws when a move reads a time older than the engine keeps', () {
        final b = bench();
        final leader = b.engine.element(Node('leader'), rest);
        leader.run(glide, const GlideParams({'x': 50}));
        drive(b.clock, everyMs(0, 100));
        final late = Move<Object?>(
          (t, start, _, world) => {
            'x': world.poseOf(leader, start.at + t - 50)['x'] ?? 0,
          },
        );

        expect(
          () => b.engine.element(Node('late'), const {'x': 0}).run(late, null),
          throwsRangeError,
        );
      });

      test("settles a follower's scheduled move before a leader lane change even without a frame between", () {
        double session(List<double> frameTimes) {
          final b = looseBench();
          final leader = b.engine.element(Node('leader'), rest);
          final followerNode = Node('follower');
          final follower = b.engine.element(followerNode, rest);
          leader.lane('boost', mode: LaneMode.add, order: 1, weight: 1);
          leader.run(glide, const GlideParams({'x': 40}));
          leader.run(hold, <String, double>{'x': 50}, lane: 'boost');
          follower.run(shadow, ShadowParams(leader, zero));
          follower.run(glide, const GlideParams({'x': 200}), at: 150);
          driveLoose(b.clock, frameTimes, {
            200: () =>
                leader.lane('boost', mode: LaneMode.add, order: 1, weight: 0),
          });
          return read(b.writer, followerNode, 'x', 300, rest);
        }

        final withMiddle = session([160, 300]);
        final withoutMiddle = session([300]);
        expect(withMiddle, greaterThan(100));
        expect(withoutMiddle, withMiddle);
      });

      test("relearns a follower's scheduled move when its leader changes at that time after a frame", () {
        double session(List<double> frameTimes) {
          final b = looseBench();
          final leader = b.engine.element(Node('leader'), rest);
          final followerNode = Node('follower');
          final follower = b.engine.element(followerNode, rest);
          leader.run(glide, const GlideParams({'x': 40}));
          follower.run(shadow, ShadowParams(leader, zero));
          follower.run(glide, const GlideParams({'x': 200}), at: 200);
          driveLoose(b.clock, frameTimes, {
            200: () => leader.run(hold, <String, double>{'x': 100}),
          });
          return read(b.writer, followerNode, 'x', 300, rest);
        }

        final withFrameAt200 = session([200, 300]);
        final withoutFrameAt200 = session([300]);
        expect(withoutFrameAt200, greaterThan(120));
        expect(withFrameAt200, withoutFrameAt200);
      });

      test('composes a follower through the tick where its earlier-created leader finishes leaving', () {
        Pose? restAt(List<double> frameTimes) {
          final b = bench();
          final leaderNode = Node('leader');
          final followerNode = Node('follower');
          final leader = b.engine.element(leaderNode, rest);
          final follower = b.engine.element(followerNode, followerRest);
          leader.run(glide, const GlideParams({'x': 60}));
          leader.removeWith(slide, const SlideParams({'x': 80}, 200));
          follower.run(carry, ShadowParams(leader, offset, 200));
          drive(b.clock, frameTimes);
          return b.writer.poseAt(followerNode, 400);
        }

        final at60 = restAt(frames(60, 400));
        final at1Ms = restAt(everyMs(0, 400));
        expect(at60, equals({'x': 110, 'y': -10}));
        expect(at1Ms, equals({'x': 110, 'y': -10}));
      });

      test('rolls back a change that introduces a follow loop, refuses self-follow, and allows a diamond', () {
        final b = bench();
        final aNode = Node('a');
        final bNode = Node('b');
        final cNode = Node('c');
        final a = b.engine.element(aNode, rest);
        final other = b.engine.element(bNode, rest);
        final third = b.engine.element(cNode, rest);
        third.run(glide, const GlideParams({'x': 80}));
        final run = a.run(shadow, ShadowParams(third, zero));
        other.run(shadow, ShadowParams(a, zero));

        expect(() => a.run(shadow, ShadowParams(a, zero)), throwsRangeError);
        drive(b.clock, everyMs(0, 100));
        expect(() => run.change(ShadowParams(other, zero)), throwsRangeError);
        drive(b.clock, everyMs(101, 300));
        expect(read(b.writer, cNode, 'x', 300, rest), greaterThan(20));
        expect(
          read(b.writer, aNode, 'x', 300, rest),
          read(b.writer, cNode, 'x', 300, rest),
        );
        expect(
          read(b.writer, bNode, 'x', 300, rest),
          read(b.writer, cNode, 'x', 300, rest),
        );

        final diamond = Move<Object?>((t, start, _, world) {
          final p1 = world.poseOf(a, start.at + t);
          final p2 = world.poseOf(third, start.at + t);
          return {'x': ((p1['x'] ?? 0) + (p2['x'] ?? 0)) / 2};
        });
        final dNode = Node('d');
        final d = b.engine.element(dNode, const {'x': 0});
        d.run(diamond, null);
        drive(b.clock, everyMs(301, 400));
        expect(
          read(b.writer, dNode, 'x', 400, const {'x': 0}),
          read(b.writer, cNode, 'x', 400, rest),
        );
      });
    },
  );
}
