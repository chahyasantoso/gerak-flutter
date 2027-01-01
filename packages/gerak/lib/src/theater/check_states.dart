import '../core/compose.dart';
import '../core/engine.dart';
import '../core/manual_clock.dart';
import '../core/types.dart';
import 'choreography.dart';
import 'role.dart';

/// One way through the states that [checkStates] went.
final class StateRoute {
  /// The states it was in, in order: two, or three when a change was interrupted by the next one.
  final List<Object?> states;

  /// How long after the first change the second one came, in ms.
  final double after;

  /// Whether it was under reduced motion.
  final bool calm;

  /// Creates a route.
  const StateRoute(this.states, {this.after = 0, this.calm = false});

  @override
  String toString() {
    final [from, next, ...rest] = [for (final state in states) _nameOf(state)];
    return [
      '$from -> $next',
      for (final last in rest) ', ${after.round()} ms later -> $last',
      if (calm) ', under reduced motion',
    ].join();
  }

  static String _nameOf(Object? state) {
    final text = '$state';
    return text.startsWith('Instance of ') ? '${state.runtimeType}' : text;
  }
}

/// Something [checkStates] found.
sealed class StateFinding {
  /// The first way it was seen on.
  final StateRoute route;

  /// Base constructor for every kind.
  const StateFinding(this.route);

  /// What tells it from another one: the same thing is told once.
  Record get _what;
}

/// A number that isn't where its place says, a long while after the last change: it takes too long,
/// or it never comes there.
final class NotInPlace extends StateFinding {
  /// The role and the number.
  final String role, key;

  /// What it shows, and what its place says.
  final double shown, place;

  /// How long it had, in ms.
  final double within;

  /// Creates a finding.
  const NotInPlace(
    super.route, {
    required this.role,
    required this.key,
    required this.shown,
    required this.place,
    required this.within,
  });

  @override
  Record get _what => (NotInPlace, role, key);

  @override
  String toString() =>
      '$role: $key is ${shown.toStringAsFixed(2)} in place of '
      '${place.toStringAsFixed(2)}, ${within.round()} ms after $route';
}

/// Something that has no place in the state and hasn't left a long while after the last change.
final class StillThere extends StateFinding {
  /// The role.
  final String role;

  /// How long it had, in ms.
  final double within;

  /// Creates a finding.
  const StillThere(super.route, {required this.role, required this.within});

  @override
  Record get _what => (StillThere, role);

  @override
  String toString() =>
      '$role has no place and is still there, ${within.round()} ms after '
      '$route';
}

/// An error that came out of the roles: a change nobody thought of, or a number that isn't finite.
final class Threw extends StateFinding {
  /// What was thrown, and from where.
  final Object error;

  /// Where it was thrown.
  final StackTrace stack;

  /// Creates a finding.
  const Threw(super.route, this.error, this.stack);

  @override
  Record get _what => (Threw, '$error');

  @override
  String toString() => '$error, on $route';
}

/// Goes from every one of [states] to every other, and interrupts each of those changes by every
/// state at four moments, in full and under reduced motion. Gives what isn't in its place [within]
/// so many ms, or threw on the way; empty when all is well.
///
/// [roles] says who is in a state. It needs no script, so nobody has to think of the ways:
///
/// ```dart
/// test('everything finds its place', () {
///   expect(checkStates(states: orders, roles: (_) => orderRoles), isEmpty);
/// });
/// ```
///
/// A number that a place leaves out has to be at rest there, and one that time moves as it says.
/// The engine's time begins at 0. Give a sealed state one example of each kind, and more of those
/// whose data moves something.
List<StateFinding> checkStates<S, E>({
  required Iterable<S> states,
  required Iterable<Role<S, E>> Function(S state) roles,
  List<double> moments = const [0, 48, 240, 400],
  double within = 5000,
}) {
  final found = <Record, StateFinding>{};
  for (final route in _routes([...states], moments)) {
    for (final finding in _walk(route, roles, within)) {
      found.putIfAbsent(finding._what, () => finding);
    }
  }
  return [...found.values];
}

/// A route with its states as what they are.
typedef _Route<S> = ({List<S> states, double after, bool calm});

/// The changes without an interruption first, so that what goes wrong is told by the shortest way.
Iterable<_Route<S>> _routes<S>(List<S> states, List<double> moments) sync* {
  for (final calm in const [false, true]) {
    for (final from in states) {
      for (final to in states) {
        if (identical(from, to)) continue;
        yield (states: [from, to], after: 0, calm: calm);
      }
    }
    for (final from in states) {
      for (final by in states) {
        if (identical(from, by)) continue;
        for (final to in states) {
          if (identical(by, to)) continue;
          for (final after in moments) {
            yield (states: [from, by, to], after: after, calm: calm);
          }
        }
      }
    }
  }
}

/// What plays a role here: compared by identity, since an old one may still be leaving.
final class _Seat {
  final String role;
  _Seat(this.role);

  @override
  String toString() => role;
}

final class _NoWriter extends Writer<_Seat> {
  @override
  void write(_Seat node, Pose pose) {}

  @override
  void detach(_Seat node, {bool keep = false}) {}
}

List<StateFinding> _walk<S, E>(
  _Route<S> way,
  Iterable<Role<S, E>> Function(S state) roles,
  double within,
) {
  final route = StateRoute(way.states, after: way.after, calm: way.calm);
  final clock = ManualClock();
  final engine = createEngine<_Seat>(
    clock: clock,
    writer: _NoWriter(),
    policy: way.calm ? MotionPolicy.reduced : MotionPolicy.full,
  );
  try {
    final [from, next, ...rest] = way.states;
    final page = Choreography<S, E, _Seat>(
      engine,
      node: _Seat.new,
      state: from,
      roles: roles(from),
    );
    clock.step(_frame);
    page.show(next, roles(next));
    for (final last in rest) {
      if (way.after > 0) clock.step(way.after);
      page.show(last, roles(last));
    }
    clock
      ..step(within)
      // Who had gone by then is taken out now.
      ..step(_frame);
    return [
      ..._misplaced(route, engine, page, way.states, roles, within),
      for (final ElementInspection(node: seat) in engine.inspectAll())
        if (page.nodeOf(seat.role) != seat)
          StillThere(route, role: seat.role, within: within),
    ];
  } catch (error, stack) {
    return [Threw(route, error, stack)];
  } finally {
    engine.dispose();
  }
}

const double _frame = 16;

/// Less than that is where a spring is taken to be at rest.
const double _near = 1e-3;

Iterable<NotInPlace> _misplaced<S, E>(
  StateRoute route,
  Engine<_Seat> engine,
  Choreography<S, E, _Seat> page,
  List<S> states,
  Iterable<Role<S, E>> Function(S state) roles,
  double within,
) sync* {
  final now = engine.time().current;
  for (final role in roles(page.state)) {
    final place = role.at(page.state);
    if (place == null) continue;
    final shown = engine.inspectNode(page.nodeOf(role.name))!.pose;
    final byTime =
        role.timed?.call(page.state, now) ?? const <String, double>{};
    final keys = {
      for (final state in states) ...?role.at(state)?.keys,
      ...role.away.keys,
      ...byTime.keys,
    };
    for (final key in keys) {
      final should = byTime[key] ?? place[key] ?? identity(key);
      final is_ = shown[key] ?? identity(key);
      if ((is_ - should).abs() <= _near) continue;
      yield NotInPlace(
        route,
        role: role.name,
        key: key,
        shown: is_,
        place: should,
        within: within,
      );
    }
  }
}
