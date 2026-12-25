import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';

import 'actor.dart';
import 'cast.dart';

/// One scene of the artwork. A scene takes over the ball and the line when it is made, from
/// wherever they are, and knows nothing of the scene before or after it, so any scene can follow
/// any other.
abstract interface class ArtScene {
  /// Lets the scene's own actors go. The next scene is made right after.
  void leave();
}

/// A scene for an exercise. This is the motion module to write for a new one.
abstract interface class ExerciseScene implements ArtScene {
  /// Plays rep number [count], from the middle of the last one if need be.
  void rep(int count);
}

/// Ms from the start of a scene to its ground spreading: the ball is on its way by then.
const groundDelay = 140.0;

/// The rep count behind a scene: each number pushes the last one out.
final class RepCounter<N> {
  final Cast<N> _cast;
  final SceneLayer<N> _layer;
  final Pose _place;
  final Pose _from;
  final Pose _to;
  Element<N>? _shown;

  /// Numbers stand at [place], come in from [from] and leave to [to].
  RepCounter(
    this._cast,
    this._layer, {
    required this._place,
    required this._from,
    required this._to,
  });

  /// Shows [count] at clock time [at].
  void show(int count, {required double at}) {
    _shown?.removeWith(
      easeTo,
      EaseToParams(to: _to, ms: 420, ease: Eases.cubicIn),
      at: at,
    );
    _shown =
        _layer.make('count $count', NumberActor(count, _layer.ground), 1, _from)
          ..run(
            springTo,
            SpringToParams(to: _place, stiffness: 190, damping: 19),
            at: at + 90,
          );
    assert(at >= _cast.now, 'a number cannot come in before now');
  }
}
