import 'types.dart';

/// A move with its params: [use] is the [Bound] that hands both to a generic callback. A class rather
/// than a generic closure, because dart2js crashes on that closure, so nothing built on gerak could
/// be compiled for the web.
final class BoundMove<P> {
  final Move<P> _move;
  final P _params;

  const BoundMove(this._move, this._params);

  R use<R>(R Function<Q>(Move<Q> move, Q params) callback) =>
      callback<P>(_move, _params);
}
