import 'package:flutter/foundation.dart';

import '../domain/reel_effect.dart';
import '../domain/reel_event.dart';
import '../domain/reel_machine.dart';
import '../domain/reel_state.dart';
import '../motion/reel_motion.dart';

/// Holds the reel's state, steps the machine for each event, hands the effect to the
/// [ReelMotion] and tells listeners when the state changed. It knows nothing about gerak.
final class ReelController extends ChangeNotifier {
  final ReelMotion _motion;
  ReelState _state;
  bool _disposed = false;

  ReelController({required this._motion, ReelState? initial})
    : _state = initial ?? const ReelState();

  ReelState get state => _state;

  void start() => _dispatch(const Started());
  void togglePlay() => _dispatch(const PlayToggled());
  void replay() => _dispatch(const Replayed());

  /// For the timeline: the scene time it showed, and whether it plays.
  void timeShown(double ms, bool playing) =>
      _dispatch(TimeShown(ms, playing: playing));

  void _dispatch(ReelEvent event) {
    if (_disposed) return;
    final step = transition(_state, event);
    final changed = !identical(step.state, _state);
    _state = step.state;
    if (step.effect is! Unchanged) _motion.play(step.effect);
    if (changed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
