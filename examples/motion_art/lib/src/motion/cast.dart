import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';

import 'actor.dart';

/// The key an actor is handed under when the scene is asked for its node.
const actorProp = 'actor';

/// The place of the shared actors in the paint order, above every scene.
const _frontZ = 1e6;

const _echoes = 3;
const _echoDelay = 38.0;

/// What passes from one scene to the next: the ball, its echoes and the line. They are never made
/// again, so each scene moves them on from where the last one left them, at the speed they had.
final class Cast<N> {
  final MotionScene<N> _scene;
  late final Ball<N> ball;
  late final Element<N> line;
  int _scenes = 0;

  Cast(this._scene) {
    line = make('line', const LineActor(), const {
      'z': _frontZ,
      'x': 900,
      'y': 210,
      'rotate': 180,
      'length': 0,
      'width': 9,
      'curl': 0,
      'drain': 0,
      'sag': 0,
      'wave': 0,
      'span': 1,
    });
    const rest = {'x': 0.0, 'y': -620.0, 'r': 66.0, 'squash': 0.0, 'lean': 0.0};
    ball = Ball._(engine, [
      make('ball', const BallActor(), {...rest, 'z': _frontZ + 20}),
      for (var i = 1; i <= _echoes; i++)
        make('echo $i', EchoActor(i), {...rest, 'z': _frontZ + 10 - i}),
    ]);
  }

  Engine<N> get engine => _scene.engine;
  double get now => engine.time().current;

  /// Makes the element that moves [actor].
  Element<N> make(String name, Actor actor, Pose rest) =>
      engine.element(_scene.node(name, {actorProp: actor}), rest);

  /// Starts a new scene over the last one: [ground] spreads from the ball, [delay] ms from now.
  /// The scene's own actors go on the layer it returns.
  SceneLayer<N> open(Ground ground, {required double delay}) {
    final layer = SceneLayer<N>._(this, ground, _scenes++);
    final at = now + delay;
    layer.make('wash', WashActor(ground), 0, const {
        'x': 0,
        'y': 0,
        'r': 0,
        'rim': 0,
      })
      ..run(follow, FollowParams(target: ball.element, ms: 0))
      ..run(
        easeTo,
        const EaseToParams(
          to: {'r': _washRadius},
          ms: _washMs,
          ease: _washEase,
        ),
        at: at,
      )
      ..run(
        keyframes,
        const KeyframesParams(
          stops: [
            Keyframe(at: 0, to: {'rim': 0}),
            Keyframe(at: _washMs * 0.5, to: {'rim': 70}),
            Keyframe(at: _washMs, to: {'rim': 0}),
          ],
        ),
        at: at,
      );
    return layer;
  }
}

/// Far enough to cover any window from anywhere in it.
const _washRadius = 2400.0;
const _washMs = 1100.0;
const _washEase = Eases.cubicIn;

/// How long after a scene starts to wash over the last one its ground is behind the title and the
/// buttons, so they can take its colours.
const washReachesEdges = _washMs * .38;

/// How long after a scene starts to wash over the last one nothing of the last one shows.
const washCovers = _washMs;

/// The ball and its echoes. The echoes make every move of the ball a little later, so they show
/// only while it is quick.
final class Ball<N> {
  final Engine<N> _engine;
  final List<Element<N>> _all;
  Ball._(this._engine, this._all);

  /// The ball itself, for others to follow.
  Element<N> get element => _all.first;

  /// Starts [move] on the ball now, or at clock time [at], and on each echo after it.
  Pending run<P>(Move<P> move, P params, {double? at, String? lane}) {
    final from = at ?? _engine.time().current;
    return Pending([
      for (final (i, element) in _all.indexed)
        element.run(move, params, at: from + i * _echoDelay, lane: lane),
    ]);
  }

  /// Fades [lane] out over [ms].
  void release(String lane, {required double ms}) {
    for (final element in _all) {
      element.release(lane, ms: ms);
    }
  }
}

/// Runs that belong together, so a newer rep can call off what an older one still had to do.
final class Pending {
  final List<Run<Object?>> _runs;
  const Pending(this._runs);

  /// Stops the runs. One that has not started yet never does.
  void cancel() {
    for (final run in _runs) {
      run.stop();
    }
  }
}

/// One scene's own actors, drawn over every earlier scene and under the ball and the line.
final class SceneLayer<N> {
  final Cast<N> _cast;
  final Ground ground;
  final int _order;
  final List<Element<N>> _made = [];
  SceneLayer._(this._cast, this.ground, this._order);

  /// Makes an actor of this scene; a higher [z] (below 100) is drawn later. It stays until
  /// [close] unless it is removed before.
  Element<N> make(String name, Actor actor, double z, Pose rest) {
    final element = _cast.make('$name of scene $_order', actor, {
      ...rest,
      'z': _order * 100.0 + z,
    });
    _made.add(element);
    return element;
  }

  /// Takes out everything still here [ms] from now, once the next scene has covered it.
  void close({required double ms}) {
    final at = _cast.now + ms;
    for (final element in _made) {
      element.remove(at: at);
    }
  }
}
