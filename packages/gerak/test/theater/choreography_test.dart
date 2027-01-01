import 'package:gerak/gerak.dart';
import 'package:gerak/theater.dart';
import 'package:gerak/tools.dart';
import 'package:test/test.dart';

import '../support/bench.dart';

/// Where a parcel is on its way to somebody.
sealed class Order {
  const Order();
}

final class Packing extends Order {
  final int things;
  const Packing([this.things = 1]);
}

final class Driving extends Order {
  /// The engine's time it leaves and arrives at.
  final double from, until;
  const Driving([this.from = 0, this.until = 1000]);
}

final class Delivered extends Order {
  const Delivered();
}

/// Something that happens and leaves no trace.
enum Bump { soft, hard }

typedef OrderRole = Role<Order, Bump>;
typedef OrderPage = Choreography<Order, Bump, Node>;

/// In every state, at a height of its own.
OrderRole box({
  Go Function(Order from, Order to)? go,
  Pose? Function(Order order, double now)? timed,
}) => Role(
  'box',
  at: (order) => switch (order) {
    Packing() => const {'y': 0},
    Driving() => const {'y': 100, 'rotate': 10},
    Delivered() => const {'y': 200},
  },
  go: go ?? (_, _) => Go.settle,
  timed: timed,
  feels: (bump) => switch (bump) {
    Bump.soft => null,
    Bump.hard => const Knock({'y': -400}),
  },
);

/// Only there while it drives, 40 to the right.
OrderRole van({Exit leaves = const Back(), Go go = Go.settle}) => Role(
  'van',
  at: (order) => order is Driving ? const {'x': 40} : null,
  away: const {'y': -300, 'opacity': 0},
  go: (_, _) => go,
  leaves: (_, _) => leaves,
);

void main() {
  late Bench b;
  late List<Node> made;
  setUp(() {
    b = bench();
    made = [];
  });

  OrderPage open(
    Order state,
    List<OrderRole> roles, {
    MotionPolicy policy = MotionPolicy.full,
  }) => OrderPage(
    b.engine..policy = policy,
    node: (name) {
      final node = Node(name);
      made.add(node);
      return node;
    },
    state: state,
    roles: roles,
  );

  void wait(double ms) =>
      drive(b.clock, everyMs(b.clock.now(), b.clock.now() + ms));

  Pose poseOf(Node node) => b.engine.inspectNode(node)!.pose;
  double at(Node node, String key) => poseOf(node)[key] ?? identity(key);

  group('a choreography', () {
    test('has everything in its place from the start', () {
      final page = open(const Driving(), [box(), van()]);
      b.engine.draw();
      expect(poseOf(page.nodeOf('box')!), {'y': 100, 'rotate': 10});
      expect(at(page.nodeOf('van')!, 'x'), 40);
      expect(at(page.nodeOf('van')!, 'opacity'), 1);
      wait(20);
      expect(b.clock.pending(), isFalse, reason: 'nothing has to move');
    });

    test('brings a thing from its place in one state to that in another', () {
      final page = open(const Packing(), [box()]);
      final node = page.nodeOf('box')!;
      page.show(const Driving(), [box()]);
      wait(100);
      expect(at(node, 'y'), inExclusiveRange(0, 100));
      wait(2000);
      expect(at(node, 'y'), 100);
      expect(at(node, 'rotate'), 10);

      page.show(const Delivered(), [box()]);
      wait(2000);
      expect(at(node, 'y'), 200);
      expect(at(node, 'rotate'), 0, reason: 'left out of a place is at rest');
      expect(page.nodeOf('box'), same(node));
    });

    test('compares places and not states', () {
      final roles = [box()];
      final page = open(const Packing(1), roles);
      wait(20);
      final before = b.writer.writes.length;
      page.show(const Packing(2), roles);
      wait(100);
      expect(b.writer.writes, hasLength(before));
      expect((page.state as Packing).things, 2);
    });

    test('leaves a number alone that goes on to the same place', () {
      const slow = Glide(1000, ease: Eases.linear);
      final role = OrderRole(
        'box',
        at: (order) => switch (order) {
          Packing() => const {},
          Driving() => const {'x': 100},
          Delivered() => const {'x': 100, 'y': 50},
        },
        go: (_, _) => slow,
      );
      final page = open(const Packing(), [role]);
      final node = page.nodeOf('box')!;
      page.show(const Driving(), [role]);
      wait(500);
      page.show(const Delivered(), [role]);
      wait(250);
      expect(at(node, 'x'), closeTo(75, .2), reason: 'not started again');
      expect(at(node, 'y'), closeTo(12.5, .2));
    });

    test('says what it may not be given', () {
      final page = open(const Packing(), [box()]);
      expect(
        () => page.show(const Packing(), [box(), box()]),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('the way there', () {
    test('waits, and what it waits for goes on until then', () {
      const go = Glide(100, ease: Eases.linear, late: 200);
      final page = open(const Packing(), [box(go: (_, _) => go)]);
      final node = page.nodeOf('box')!;
      page.show(const Driving(), [box(go: (_, _) => go)]);
      wait(199);
      expect(at(node, 'y'), 0);
      wait(51);
      expect(at(node, 'y'), closeTo(50, 1e-6));
      wait(100);
      expect(at(node, 'y'), 100);
    });

    test('that still waits is called off when something else is asked for', () {
      Go go(Order from, Order to) =>
          to is Driving ? Go.settle.after(400) : Go.settle;
      final page = open(const Packing(), [box(go: go)]);
      final node = page.nodeOf('box')!;
      page.show(const Driving(), [box(go: go)]);
      wait(100);
      page.show(const Delivered(), [box(go: go)]);
      wait(3000);
      expect(at(node, 'y'), 200);
      expect(at(node, 'rotate'), 0);
    });

    test('that still waits comes for the numbers that were not asked for', () {
      const go = Glide(100, ease: Eases.linear, late: 400);
      final role = OrderRole(
        'box',
        at: (order) => switch (order) {
          Packing() => const {},
          Driving() => const {'x': 100, 'y': 100},
          Delivered() => const {'x': 100, 'y': -50},
        },
        go: (_, to) => to is Driving ? go : Go.jump,
      );
      final page = open(const Packing(), [role]);
      final node = page.nodeOf('box')!;
      page.show(const Driving(), [role]);
      wait(300);
      page.show(const Delivered(), [role]);
      wait(1);
      expect(at(node, 'y'), -50);
      expect(at(node, 'x'), 0);
      wait(149);
      expect(at(node, 'x'), closeTo(50, 1e-6), reason: 'at the time it had');
      expect(at(node, 'y'), -50);
      wait(100);
      expect(at(node, 'x'), 100);
    });

    test('may be another one for each number', () {
      const go = Apart({
        'rotate': Jump(),
        'y': Jump(late: 50),
      }, rest: Go.settle);
      final page = open(const Packing(), [box(go: (_, _) => go)]);
      final node = page.nodeOf('box')!;
      page.show(const Driving(), [box(go: (_, _) => go)]);
      wait(1);
      expect(poseOf(node), {'y': 0, 'rotate': 10});
      wait(50);
      expect(poseOf(node), {'y': 100, 'rotate': 10});
    });

    test('keeps the numbers that go together on a straight line', () {
      const go = Glide(400, ease: Eases.linear, distance: {'x': 100, 'y': 100});
      final role = OrderRole(
        'box',
        at: (order) => order is Packing ? const {} : const {'x': 100, 'y': 25},
        go: (_, _) => go,
      );
      final page = open(const Packing(), [role]);
      final node = page.nodeOf('box')!;
      page.show(const Driving(), [role]);
      wait(200);
      expect(at(node, 'x'), closeTo(50, 1e-6));
      expect(at(node, 'y'), closeTo(12.5, 1e-6));
    });

    test('tells by a cue that it sets off, once, and not when called off', () {
      final heard = <(double, String)>[];
      b.engine.onCue((cue) => heard.add((cue.at, cue.name)));
      final roles = [
        box(go: (_, _) => const Swing(300, late: 100, cue: 'thud')),
      ];
      final page = open(const Packing(), roles);
      page.show(const Driving(), roles);
      wait(200);
      expect(heard, [(100, 'thud')], reason: 'y and rotate go together');
      page.show(const Delivered(), roles);
      wait(50);
      page.show(const Driving(), roles);
      wait(500);
      expect(heard, hasLength(2));
      expect(heard.last.$1, 350);
    });
  });

  group('coming and going', () {
    test('comes from where it is away, and keeps what away leaves out', () {
      final page = open(const Packing(), [van()]);
      expect(page.nodeOf('van'), isNull);
      page.show(const Driving(), [van()]);
      final node = page.nodeOf('van')!;
      b.engine.draw();
      expect(poseOf(node), {'x': 40, 'y': -300, 'opacity': 0});
      wait(2000);
      expect(poseOf(node), {'x': 40, 'y': 0, 'opacity': 1});
    });

    test('goes back there and is gone', () {
      final page = open(const Driving(), [van()]);
      final node = page.nodeOf('van')!;
      wait(20);
      page.show(const Delivered(), [van()]);
      expect(page.nodeOf('van'), isNull);
      wait(100);
      expect(at(node, 'y'), inExclusiveRange(-300, 0));
      expect(at(node, 'x'), 40);
      wait(2000);
      expect(b.writer.detached.map((it) => it.node), [node]);
    });

    test('turns round when it is called back: same node, same speed', () {
      final page = open(const Driving(), [van()]);
      final node = page.nodeOf('van')!;
      wait(20);
      page.show(const Delivered(), [van()]);
      wait(80);
      final speed = b.engine.inspectNode(node)!.speeds['y']!;
      final y = at(node, 'y');
      page.show(const Driving(), [van()]);
      expect(page.nodeOf('van'), same(node));
      wait(1);
      expect(at(node, 'y') - y, closeTo(speed / 1000, .05));
      wait(2000);
      expect(poseOf(node), {'x': 40, 'y': 0, 'opacity': 1});
      expect(b.writer.detached.where((it) => !it.keep), isEmpty);
      expect(made, hasLength(1));
    });

    test('called back, every number finds its place, also what waited', () {
      const go = Apart({'x': Jump(late: 300)}, rest: Go.settle);
      final role = OrderRole(
        'van',
        at: (order) => switch (order) {
          Packing() => null,
          Driving() => const {'x': 40},
          Delivered() => const {'x': 90},
        },
        // Where it goes in y is where it is already.
        away: const {'y': 0, 'scale': 0},
        go: (_, _) => go,
      );
      final page = open(const Driving(), [role]);
      final node = page.nodeOf('van')!;
      page.show(const Delivered(), [role]);
      wait(100);
      page.show(const Packing(), [role]);
      wait(100);
      page.show(const Delivered(), [role]);
      wait(2000);
      expect(page.nodeOf('van'), same(node));
      expect(poseOf(node), {'x': 90, 'y': 0, 'scale': 1});
    });

    test('comes anew once it is gone', () {
      final page = open(const Driving(), [van()]);
      page.show(const Delivered(), [van()]);
      wait(2000);
      page.show(const Driving(), [van()]);
      wait(2000);
      expect(made, hasLength(2));
      expect(poseOf(page.nodeOf('van')!), {'x': 40, 'y': 0, 'opacity': 1});
    });

    test('off for good is not called back: a new one comes', () {
      const torn = Off({'y': 900}, Glide(300));
      final page = open(const Driving(), [van(leaves: torn)]);
      final old = page.nodeOf('van')!;
      page.show(const Delivered(), [van(leaves: torn)]);
      wait(100);
      page.show(const Driving(), [van(leaves: torn)]);
      final young = page.nodeOf('van')!;
      expect(young, isNot(same(old)));
      wait(100);
      expect(at(old, 'y'), greaterThan(0), reason: 'flies on');
      wait(2000);
      expect(b.engine.inspectNode(old), isNull);
      expect(at(young, 'y'), 0);
    });

    test('leaves late, and then a cue that waits is called off with it', () {
      final heard = <String>[];
      b.engine.onCue((cue) => heard.add(cue.name));
      const leaves = Back(Swing(200, late: 200, cue: 'off'));
      final page = open(const Driving(), [van(leaves: leaves)]);
      final node = page.nodeOf('van')!;
      wait(20);
      page.show(const Delivered(), [van(leaves: leaves)]);
      wait(100);
      expect(at(node, 'y'), 0);
      page.show(const Driving(), [van(leaves: leaves)]);
      wait(1000);
      expect(heard, isEmpty);
      page.show(const Delivered(), [van(leaves: leaves)]);
      wait(1000);
      expect(heard, ['off']);
      expect(b.engine.inspectNode(node), isNull);
    });

    test('a role that is taken off the list leaves, one that is added comes, '
        'and the rest stays', () {
      final page = open(const Driving(), [box(), van()]);
      final node = page.nodeOf('box');
      page.show(const Driving(), [box()]);
      expect(page.nodeOf('van'), isNull);
      expect(page.nodeOf('box'), same(node));
      page.show(const Driving(), [box(), van()]);
      wait(2000);
      expect(at(page.nodeOf('van')!, 'y'), 0);
    });

    test('clear takes everything off at once, also what is leaving', () {
      const torn = Off({'y': 900}, Glide(900));
      final page = open(const Driving(), [box(), van(leaves: torn)]);
      page.show(const Packing(), [box(), van(leaves: torn)]);
      wait(100);
      page.clear();
      wait(20);
      expect(b.engine.inspectAll(), isEmpty);
      expect(b.clock.pending(), isFalse);
      expect(page.nodeOf('box'), isNull);
    });
  });

  group('numbers the time moves', () {
    Pose? left(Order order, double now) => switch (order) {
      Driving(:final from, :final until) => {
        'left': ((until - now) / (until - from)).clamp(0, 1),
      },
      Packing() || Delivered() => null,
    };

    test('follow the state, and stay as they were when it is over', () {
      final roles = [box(timed: left)];
      final page = open(const Driving(0, 1000), roles);
      final node = page.nodeOf('box')!;
      wait(250);
      expect(at(node, 'left'), closeTo(.75, 1e-9));
      // The data changes: twice as long.
      page.show(const Driving(0, 2000), roles);
      wait(250);
      expect(at(node, 'left'), closeTo(.75, 1e-9));
      page.show(const Delivered(), roles);
      wait(2000);
      expect(at(node, 'left'), closeTo(.75, 1e-9));
      expect(at(node, 'y'), 200);
      expect(b.clock.pending(), isFalse, reason: 'nothing moves any more');
    });

    test('go to their place in a state where time does not move them', () {
      final role = OrderRole(
        'ring',
        at: (order) => switch (order) {
          Packing() => const {'left': 1},
          Driving() => const {},
          Delivered() => const {'left': 0},
        },
        timed: left,
      );
      final page = open(const Packing(), [role]);
      final node = page.nodeOf('ring')!;
      page.show(const Driving(0, 1000), [role]);
      wait(400);
      expect(at(node, 'left'), closeTo(.6, 1e-9));
      page.show(const Driving(0, 800), [role]);
      wait(100);
      expect(at(node, 'left'), closeTo(.375, 1e-9), reason: 'still the time');
      page.show(const Delivered(), [role]);
      wait(2000);
      expect(at(node, 'left'), 0);
    });

    test('may be over before the state is, and begin again in the next', () {
      Pose? untilThen(Order order, double now) => switch (order) {
        Driving(:final until) when now <= until => {'left': until - now},
        _ => null,
      };
      final roles = [box(timed: untilThen)];
      final page = open(const Driving(0, 100), roles);
      final node = page.nodeOf('box')!;
      wait(200);
      expect(at(node, 'left'), 0);
      expect(b.clock.pending(), isFalse);
      page.show(const Driving(0, 1000), roles);
      wait(100);
      expect(at(node, 'left'), 700);
    });

    test('leave nothing behind when it is shown over and over', () {
      final roles = [box(timed: left)];
      final page = open(const Driving(0, 9000), roles);
      for (var i = 0; i < 300; i += 1) {
        page.show(const Driving(0, 9000), roles);
        wait(16);
      }
      expect(b.engine.stats().activeRuns, 1);
      final held = b.engine.inspectNode(page.nodeOf('box'))!.runs;
      expect(held.length, lessThan(4));
    });

    test('stop in a thing that leaves', () {
      final role = OrderRole(
        'ring',
        at: (order) => order is Driving ? const {} : null,
        timed: left,
      );
      final page = open(const Driving(0, 1000), [role]);
      final node = page.nodeOf('ring')!;
      wait(200);
      page.show(const Packing(), [role]);
      wait(100);
      expect(at(node, 'left'), closeTo(.8, 1e-9));
      page.show(const Driving(0, 1000), [role]);
      wait(100);
      expect(page.nodeOf('ring'), same(node));
      expect(at(node, 'left'), closeTo(.6, 1e-9));
    });
  });

  test('an effect knocks who feels it, and it comes back to its place', () {
    final page = open(const Driving(), [box(), van()]);
    final node = page.nodeOf('box')!;
    wait(20);
    page.tell(Bump.soft);
    wait(50);
    expect(at(node, 'y'), 100);
    page.tell(Bump.hard);
    wait(50);
    expect(at(node, 'y'), lessThan(95));
    wait(3000);
    expect(at(node, 'y'), closeTo(100, 1e-3));
  });

  group('under reduced motion', () {
    test('everything is in its place at once, and nothing waits', () {
      const go = Apart({'rotate': Glide(400)}, rest: Swing(400, late: 300));
      final roles = [box(go: (_, _) => go), van()];
      final page = open(const Packing(), roles, policy: MotionPolicy.reduced);
      page.show(const Driving(), roles);
      wait(1);
      expect(poseOf(page.nodeOf('box')!), {'y': 100, 'rotate': 10});
      expect(poseOf(page.nodeOf('van')!), {'x': 40, 'y': 0, 'opacity': 1});
      final van_ = page.nodeOf('van')!;
      page.show(const Delivered(), roles);
      wait(2);
      expect(b.engine.inspectNode(van_), isNull);
    });

    test('an opacity that glides still fades', () {
      final role = van(go: const Glide(200, ease: Eases.linear));
      final page = open(const Packing(), [role], policy: MotionPolicy.reduced);
      page.show(const Driving(), [role]);
      wait(100);
      final pose = poseOf(page.nodeOf('van')!);
      expect(pose['y'], 0);
      expect(pose['opacity'], closeTo(.5, 1e-6));
    });

    test('what leaves fades where it is, and does not travel first', () {
      const torn = Off({
        'y': 900,
        'opacity': 0,
      }, Glide(200, ease: Eases.linear));
      final roles = [van(leaves: torn)];
      final page = open(const Driving(), roles, policy: MotionPolicy.reduced);
      final node = page.nodeOf('van')!;
      page.show(const Delivered(), roles);
      wait(100);
      expect(at(node, 'y'), 0);
      expect(at(node, 'opacity'), closeTo(.5, 1e-6));
      wait(110);
      expect(b.engine.inspectNode(node), isNull);
    });

    test('switched on while something leaves, it stays where it got to', () {
      const torn = Off({
        'y': 900,
        'opacity': 0,
      }, Glide(200, ease: Eases.linear));
      final roles = [van(leaves: torn)];
      final page = open(const Driving(), roles);
      final node = page.nodeOf('van')!;
      page.show(const Delivered(), roles);
      wait(100);
      b.engine.policy = MotionPolicy.reduced;
      wait(50);
      expect(at(node, 'y'), closeTo(450, 1e-6));
      expect(at(node, 'opacity'), lessThan(.5));
      wait(300);
      expect(b.engine.inspectNode(node), isNull);
    });

    test('what leaves in a spring is gone, and never seen elsewhere', () {
      final page = open(const Driving(), [van()], policy: MotionPolicy.reduced);
      final node = page.nodeOf('van')!;
      wait(20);
      page.show(const Delivered(), [van()]);
      wait(3);
      expect(b.engine.inspectNode(node), isNull);
      expect(
        b.writer.writes
            .where((it) => it.node == node)
            .map((it) => it.pose['y'] ?? 0),
        everyElement(0),
      );
    });

    test('switched on halfway, what moves is in its place at once', () {
      const go = Glide(1000);
      final page = open(const Packing(), [box(go: (_, _) => go)]);
      page.show(const Driving(), [box(go: (_, _) => go)]);
      wait(300);
      b.engine.policy = MotionPolicy.reduced;
      wait(1);
      expect(poseOf(page.nodeOf('box')!), {'y': 100, 'rotate': 10});
    });

    test('cues are still heard', () {
      final heard = <String>[];
      b.engine.onCue((cue) => heard.add(cue.name));
      final roles = [
        box(go: (_, _) => const Swing(300, late: 100, cue: 'thud')),
      ];
      final page = open(const Packing(), roles, policy: MotionPolicy.reduced);
      page.show(const Driving(), roles);
      wait(2);
      expect(heard, ['thud']);
    });
  });

  test('is recorded as any motion is, and replays the same', () {
    final recording = record(b.engine);
    final roles = [
      box(go: (_, _) => const Swing(300, late: 40, cue: 'thud')),
      van(),
    ];
    final page = open(const Packing(), roles);
    page.show(const Driving(), roles);
    wait(150);
    page.show(const Packing(), roles);
    wait(50);
    page.show(const Driving(), roles);
    wait(1000);
    recording.stop();

    final clock = ManualClock(0);
    final again = CollectingWriter<Node>(clock);
    replay(
      recording.calls,
      clock: clock,
      writer: again,
      times: everyMs(1, b.clock.now()),
    );
    for (final node in made) {
      for (var time = 1.0; time < b.clock.now(); time += 7) {
        expect(again.poseAt(node, time), b.writer.poseAt(node, time));
      }
    }
  });
}
