import '../core/compose.dart';
import '../core/types.dart';
import '../moves/check.dart';
import '../moves/math/spring.dart';
import '../moves/springs.dart';
import 'role.dart';
import 'way.dart';

/// Brings every [Role] to its place for the state the app is in, from wherever it is.
///
/// It decides nothing: the app says which state it is in, as an enum or a sealed class with data. Only
/// the places are compared, so nothing moves when the data changes and the place doesn't.
///
/// ```dart
/// final page = Choreography<Order, Never, GerakNode>(
///   engine,
///   node: (name) => GerakNode(name: name),
///   state: order,
///   roles: roles,
/// );
/// page.show(nextOrder, roles);
/// ```
final class Choreography<S, E, N> {
  final Engine<N> _engine;
  final N Function(String name) _node;
  S _state;

  /// Those that have a place in the state, by name.
  final Map<String, _Part<S, E, N>> _present = {};

  /// Those that are on their way out, and for a while those that are gone.
  final List<({_Part<S, E, N> part, Exit exit})> _leaving = [];

  /// Puts everything in its place for [state]. Each role that comes, now or later, gets an element on
  /// [engine] with what [node] makes for its name.
  Choreography(
    this._engine, {
    required this._node,
    required this._state,
    required Iterable<Role<S, E>> roles,
  }) {
    for (final role in roles) {
      final place = _placeOf(role, _state);
      if (place == null) continue;
      (_present[role.name] = _join(role, place)).follow(_state);
    }
  }

  /// The state everything is in its place for, or on its way there.
  S get state => _state;

  /// What plays the role called [name] now, or null when it has no place. What is leaving has none.
  N? nodeOf(String name) => _present[name]?.element.node;

  /// The app is in [state] now, with [roles] in it: who has got a place comes, who has none any more
  /// leaves, and the others go to theirs.
  ///
  /// Call it at any moment, also when it is the same state with other roles.
  void show(S state, Iterable<Role<S, E>> roles) {
    final from = _state;
    _state = state;
    final cast = {for (final role in roles) role.name: role};
    assert(cast.length == roles.length, 'two roles have the same name');
    final places = {
      for (final role in roles) role.name: ?_placeOf(role, state),
    };

    for (final name in [..._present.keys]) {
      if (!places.containsKey(name)) {
        final part = _present.remove(name)!;
        final role = part.role = cast[name] ?? part.role;
        final exit = role.leaves(from, state);
        part.leave(exit);
        _leaving.add((part: part, exit: exit));
      }
    }
    for (final MapEntry(key: name, value: place) in places.entries) {
      final role = cast[name]!;
      final part = _present[name] ??=
          _calledBack(name) ?? _join(role, {...place, ...role.away});
      part
        ..role = role
        ..follow(state)
        ..goTo(place, role.go(from, state));
    }
    _leaving.removeWhere((it) => it.part.isGone);
  }

  /// Something happened: who feels it is knocked, and nobody's place changes.
  void tell(E effect) {
    for (final part in _present.values) {
      part.feel(effect);
    }
  }

  /// Takes everything off at once.
  void clear() {
    for (final part in [
      ..._present.values,
      for (final it in _leaving) it.part,
    ]) {
      part.element.remove(now: true);
    }
    _present.clear();
    _leaving.clear();
  }

  Pose? _placeOf(Role<S, E> role, S state) {
    final place = role.at(state);
    if (place != null) checkFinite(role.name, place);
    return place;
  }

  _Part<S, E, N> _join(Role<S, E> role, Pose start) => _Part(
    role,
    _engine,
    _engine.element(_node(role.name), start),
    Pose.of(start),
  );

  /// The one called [name] that is on its [Back] way, turned round, or null.
  _Part<S, E, N>? _calledBack(String name) {
    final index = _leaving.indexWhere(
      (it) => it.part.role.name == name && it.exit is Back,
    );
    if (index < 0) return null;
    final part = _leaving.removeAt(index).part;
    return part.stay() ? part : null;
  }
}

/// Numbers that set off at a time still to come.
typedef _Ahead = ({Way way, Pose to, double at, Run<Object?> run});

/// A role and the element that plays it.
final class _Part<S, E, N> {
  Role<S, E> role;
  final Engine<N> engine;
  final Element<N> element;

  /// Where each number was last sent.
  final Pose _sent;

  /// The numbers that won't get where they were sent by themselves: time or an exit has moved them
  /// since, or their run was called off.
  final Set<String> _astray = {};

  List<_Ahead> _ahead = [];

  /// The numbers that time moves now, and the run that does it.
  ({Set<String> keys, Run<Object?> run})? _timed;

  /// Takes the cue of an exit back that has not begun.
  void Function()? _hushExit;

  _Part(this.role, this.engine, this.element, this._sent);

  double get _now => engine.time().current;

  bool get isGone => engine.inspectNode(element.node) == null;

  /// When a [way] that is asked for now sets off.
  double _startOf(Way way) => engine.policy.isReduced ? _now : _now + way.late;

  /// Sends the numbers to [place] that were on their way to another one.
  void goTo(Pose place, Go go) {
    final byWay = <Way, Pose>{};
    for (final key in {..._sent.keys, ...place.keys}) {
      final to = place[key] ?? identity(key);
      final was = _sent[key] ?? identity(key);
      _sent[key] = to;
      if (_timed?.keys.contains(key) ?? false) continue;
      if (_astray.remove(key) || was != to) {
        (byWay[go.of(key)] ??= {})[key] = to;
      }
    }
    _callOff({for (final numbers in byWay.values) ...numbers.keys});
    byWay.forEach((way, to) => _setOff(way, to, _startOf(way)));
  }

  void _setOff(Way way, Pose to, double at) {
    final run = way.to(to)<Run<Object?>>(
      <P>(move, params) => element.run(move, params, at: at),
    );
    if (way.cue case final cue?) engine.cue(cue, at: at, run: run);
    if (at > _now) _ahead.add((way: way, to: to, at: at, run: run));
  }

  /// Takes [keys] out of what has not set off yet. The numbers that were to go with them still do,
  /// at the time they had.
  void _callOff(Set<String> keys) {
    final waiting = _ahead.where((it) => it.at > _now).toList();
    _ahead = [];
    for (final it in waiting) {
      if (!it.to.keys.any(keys.contains)) {
        _ahead.add(it);
        continue;
      }
      it.run.stop();
      final rest = {
        for (final MapEntry(:key, :value) in it.to.entries)
          if (!keys.contains(key)) key: value,
      };
      if (rest.isNotEmpty) _setOff(it.way, rest, it.at);
    }
  }

  /// Has time move the numbers that it moves in [state], and no others any more.
  void follow(S state) {
    _stopTime();
    final timed = role.timed;
    final keys = timed?.call(state, _now)?.keys.toSet();
    if (timed == null || keys == null) return;
    _astray.addAll(keys);
    _callOff(keys);
    _timed = (
      keys: keys,
      run: element.run(_passes, (double now) => timed(state, now)),
    );
  }

  void _stopTime() {
    _timed?.run.stop();
    _timed = null;
  }

  /// Shows what [role] says for each moment, and is over when it says nothing.
  static final _passes = Move<Pose? Function(double now)>(
    (t, start, at, _) => at(start.at + t),
    name: 'timed',
  );

  void feel(E effect) {
    if (role.feels?.call(effect) case Knock(
      :final speed,
      :final ms,
      :final bounce,
    )) {
      element.run(
        kick,
        KickParams(
          speed: speed,
          spring: SpringOptions.feel(ms: ms, bounce: bounce),
        ),
        // A lane that adds, so the place under it is never touched.
        lane: 'knock',
      );
    }
  }

  void leave(Exit exit) {
    _stopTime();
    for (final it in _ahead) {
      _astray.addAll(it.to.keys);
    }
    _ahead = [];
    element.stop(waiting: true);
    final to = switch (exit) {
      Back() => role.away,
      Off(:final to) => to,
    };
    _sent.addAll(to);
    _astray.addAll(to.keys);
    final at = _startOf(exit.way);
    exit.way.to(to)<void>(
      <P>(move, params) =>
          element.removeWith(_withoutTravel(move), params, at: at),
    );
    if (exit.way.cue case final cue?) _hushExit = engine.cue(cue, at: at);
  }

  /// [exit], but under reduced motion only the opacity changes: a thing fades where it is, or is gone,
  /// and is never seen on the way out or where it would have ended.
  static Move<P> _withoutTravel<P>(Move<P> exit) => Move(
    (t, start, params, world) {
      final pose = exit(t, start, params, world);
      if (pose == null || !start.calm) return pose;
      return {
        for (final MapEntry(:key, :value) in pose.entries)
          key: key == 'opacity' ? value : start.pose[key] ?? identity(key),
      };
    },
    name: exit.name,
    cuts: exit.cuts,
    timing: exit.timing,
  );

  /// Calls [leave] off, if the element is still there. Its numbers wait to be sent somewhere.
  bool stay() {
    if (!element.stay()) return false;
    _hushExit?.call();
    _hushExit = null;
    return true;
  }
}
