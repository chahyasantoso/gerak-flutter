import '../core/types.dart';
import 'way.dart';

/// One thing in a [Choreography]: where it is in each state of the app, [S], and how it gets there.
///
/// [E] is what can happen in the app that leaves no trace; `Never` when nothing does.
base class Role<S, E> {
  /// Tells it from the others. A role with the same name is the same thing, also in a new list.
  final String name;

  /// Its place in a state, or null where it isn't there. A number that a place leaves out is at
  /// rest: 1 for a scale or the opacity, 0 for all else.
  ///
  /// A `switch` that names every state has the compiler find the one that was forgotten.
  final Pose? Function(S state) at;

  /// How it gets from its place in one state to that in another, and to its first one when it
  /// comes. Only the numbers whose place has changed set off.
  final Go Function(S from, S to) go;

  /// How it leaves when it has no place in the new state, or is taken off the list.
  final Exit Function(S from, S to) leaves;

  /// Where it comes from, and where it goes with [Back]. The numbers that are left out are as in its
  /// place, so `{'y': -640}` falls straight down to wherever that is.
  final Pose away;

  /// The numbers that time itself moves in a state, such as what is left of a wait: asked every
  /// frame with the engine's time, in ms. Null where there are none; then they stay as they were last, unless
  /// their place says otherwise. Return the same keys every time.
  ///
  /// The engine draws every frame for as long as there are some.
  final Pose? Function(S state, double now)? timed;

  /// What it feels of something that happens, or null: a [Knock], after which it is back in its
  /// place.
  final Knock? Function(E effect)? feels;

  /// Creates a role called [name] with its place in each state.
  const Role(
    this.name, {
    required this.at,
    this.go = _settle,
    this.leaves = _back,
    this.away = const {'scale': 0},
    this.timed,
    this.feels,
  });

  static Go _settle(Object? from, Object? to) => Go.settle;
  static Exit _back(Object? from, Object? to) => const Back();
}

/// A push that springs back.
final class Knock {
  /// Units a second that each number is pushed by.
  final Pose speed;

  /// How long the spring back takes to the eye, in ms.
  final double ms;

  /// How much it rings, above -1 and below 1.
  final double bounce;

  /// Pushes by [speed].
  const Knock(this.speed, {this.ms = 420, this.bounce = .45});
}
