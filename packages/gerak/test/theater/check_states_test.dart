import 'package:gerak/gerak.dart';
import 'package:gerak/theater.dart';
import 'package:test/test.dart';

enum Player { cover, playing, paused, done }

Role<Player, Never> role(
  String name,
  Pose? Function(Player state) at, {
  Go Function(Player from, Player to)? go,
  Exit leaves = const Back(),
  Pose away = const {'scale': 0},
  Pose? Function(Player state, double now)? timed,
}) => Role(
  name,
  at: at,
  go: go ?? (_, _) => Go.settle,
  leaves: (_, _) => leaves,
  away: away,
  timed: timed,
);

/// A bit of everything a role can ask for, and the cases that are easy to get wrong: a number that is
/// where it should be only by where it was last sent, and one that time takes over while it waits.
final List<Role<Player, Never>> everything = [
  role(
    'button',
    (state) => switch (state) {
      Player.cover => const {'y': 300},
      Player.playing => const {'y': -40, 'scale': 3},
      Player.paused => const {'y': -40, 'scale': 3, 'x': 20},
      Player.done => const {},
    },
    go: (from, to) => switch ((from, to)) {
      (Player.playing, Player.done) => Go.bounce.after(360),
      (_, Player.paused) => const Apart({
        'x': Jump(late: 200),
      }, rest: Glide(300, distance: {'y': 340})),
      _ => Go.bounce,
    },
  ),
  role(
    'sheet',
    (state) => state == Player.playing ? const {'x': 30} : null,
    leaves: const Off({'y': 900}, Glide(300, late: 120)),
    away: const {'y': -600},
  ),
  role(
    'tag',
    (state) => switch (state) {
      Player.cover => const {'x': 40},
      Player.playing => const {'x': 100},
      Player.paused => null,
      Player.done => const {},
    },
    away: const {'x': 0, 'opacity': 0},
  ),
  role(
    'ring',
    (state) => switch (state) {
      Player.cover => null,
      Player.playing => const {},
      Player.paused => const {'left': .5},
      Player.done => const {'left': 0},
    },
    go: (_, _) => Go.glide.after(60),
    timed: (state, now) =>
        state == Player.playing ? {'left': 1 - now / 1e6} : null,
  ),
];

void main() {
  List<StateFinding> check(
    List<Role<Player, Never>> roles, {
    double within = 5000,
  }) => checkStates(states: Player.values, roles: (_) => roles, within: within);

  test('finds nothing when all ends in its place', () {
    expect(check(everything), isEmpty);
  });

  test('goes from every state to every other, through every third', () {
    final seen = <(Player, Player)>{};
    check([
      role(
        'button',
        (state) => {'y': state.index * 10},
        go: (from, to) {
          seen.add((from, to));
          return Go.settle;
        },
      ),
    ]);
    expect(seen, {
      for (final from in Player.values)
        for (final to in Player.values)
          if (from != to) (from, to),
    });
  });

  test('tells what is not in its place in time, and how it came there', () {
    final found = check([
      role(
        'button',
        (state) => state == Player.done ? const {'y': 100} : const {},
        go: (from, to) => (from, to) == (Player.paused, Player.done)
            ? const Glide(9000)
            : Go.settle,
      ),
    ]);
    final finding = found.single as NotInPlace;
    expect(finding.role, 'button');
    expect(finding.key, 'y');
    expect(finding.place, 100);
    expect(finding.shown, lessThan(99));
    expect(finding.route.states, [Player.paused, Player.done]);
    expect(
      '$finding',
      'button: y is ${finding.shown.toStringAsFixed(2)} in place of 100.00, '
          '5000 ms after Player.paused -> Player.done',
    );
  });

  test('tells what has not gone', () {
    final found = check([
      role(
        'sheet',
        (state) => state == Player.cover ? const {} : null,
        leaves: const Off({'y': 900}, Glide(9000)),
      ),
    ]);
    expect(found.single, isA<StillThere>());
    expect('${found.single}', startsWith('sheet has no place and is still '));
  });

  test('tells where the table throws', () {
    final found = check([
      role(
        'button',
        (state) => {'y': state.index * 10},
        go: (from, to) => switch ((from, to)) {
          (Player.done, Player.cover) => throw StateError('no such change'),
          _ => Go.settle,
        },
      ),
    ]);
    final finding = found.single as Threw;
    expect(finding.error, isStateError);
    expect('$finding', contains('no such change'));
    expect('$finding', contains('Player.done -> Player.cover'));
  });

  test('a number that is not finite is told too', () {
    final found = check([
      role('button', (state) => {'y': state.index / 0}),
    ]);
    expect(found, isNotEmpty);
    expect(found, everyElement(isA<Threw>()));
  });

  test('looks at reduced motion too', () {
    final found = check([
      role(
        'button',
        (state) => state == Player.done ? const {'opacity': 0} : const {},
        // A fade still plays there; only too slow when it is not seen otherwise.
        go: (_, _) => const Glide(3000),
      ),
    ], within: 2000);
    expect(found, hasLength(1), reason: 'the same thing is told once');
  });

  test('names a state by its class when it has no text of its own', () {
    final found = checkStates<_Trip, Never>(
      states: const [_Trip(0), _Trip(1)],
      roles: (_) => [
        Role(
          'car',
          at: (trip) => {'x': trip.km},
          go: (_, _) => const Glide(9000),
        ),
      ],
    );
    expect('${found.single}', endsWith('after _Trip -> _Trip'));
  });
}

final class _Trip {
  final double km;
  const _Trip(this.km);
}
