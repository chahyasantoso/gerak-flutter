import 'package:flutter/foundation.dart';
import 'package:gerak/gerak.dart';

/// Several signals of an engine as one [Listenable], for a painter or a widget that follows them: it
/// tells its listeners once in each frame in which any of them changed, however many did.
///
/// ```dart
/// final camera = SignalListenable(engine, [turn, tilt, near]);
/// CustomPaint(painter: FloorPainter(camera)); // passes `repaint: camera` to CustomPainter
/// ```
///
/// It watches only while somebody listens, so there is nothing to dispose.
final class SignalListenable extends ChangeNotifier {
  final Engine<Object?> _engine;
  final List<Signal> _signals;
  void Function()? _stop;

  /// Follows [signals], which [engine] made.
  SignalListenable(this._engine, Iterable<Signal> signals)
    : _signals = List.unmodifiable(signals);

  /// What the signals read now, in the order they were given.
  List<double> get values => [for (final signal in _signals) signal.current];

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _stop ??= _watch();
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners) _unwatch();
  }

  @override
  void dispose() {
    _unwatch();
    super.dispose();
  }

  void Function() _watch() {
    // The engine passes the values on the first tick too, when they are no news yet.
    var known = values;
    return _engine.watchAny(_signals, (values) {
      if (listEquals(values, known)) return;
      known = values;
      notifyListeners();
    });
  }

  void _unwatch() {
    _stop?.call();
    _stop = null;
  }
}
