import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' show Pose;
import 'package:gerak/theater.dart';

/// One thing shown in a [GerakTheater]: a [Role] with the [child] widget it moves.
///
/// [S] is the app's state, and [E] is what can happen that leaves no trace (`Never` when nothing
/// does).
final class Prop<S, E> extends Role<S, E> {
  /// The widget shown at this prop's pose.
  final Widget child;

  /// Creates a prop called [name] with its place in each state and the [child] it shows.
  const Prop(
    super.name, {
    required super.at,
    super.go,
    super.leaves,
    super.away,
    super.timed,
    super.feels,
    required this.child,
  });

  /// Shows [role] as [child]: for rules that live in a file of their own, with no widgets in it, where
  /// `checkStates` can go through them.
  Prop.of(Role<S, E> role, {required this.child})
    : super(
        role.name,
        at: role.at,
        go: role.go,
        leaves: role.leaves,
        away: role.away,
        timed: role.timed,
        feels: role.feels,
      );

  /// A prop that stays at [here] in every state.
  Prop.always(
    super.name, {
    Pose here = const {},
    super.go,
    super.leaves,
    super.away,
    super.timed,
    super.feels,
    required this.child,
  }) : super(at: (_) => here);

  /// A prop that is at [here] while [on] returns true and not there otherwise.
  ///
  /// With `during`, the compiler cannot find a forgotten state; use the default constructor with a
  /// `switch` over sealed states when every state should be checked.
  Prop.during(
    super.name, {
    required bool Function(S state) on,
    Pose here = const {},
    super.go,
    super.leaves,
    super.away,
    super.timed,
    super.feels,
    required this.child,
  }) : super(at: (state) => on(state) ? here : null);
}
