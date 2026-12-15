import 'package:flutter/foundation.dart';

import '../domain/bumper_effect.dart';
import '../domain/bumper_event.dart';
import '../domain/bumper_machine.dart';
import '../domain/bumper_state.dart';
import '../motion/bumper_motion.dart';

/// Holds the bumper's state, steps the machine for each event, hands the effect to the
/// [BumperMotion] and tells listeners when the state changed. It knows nothing about gerak.
final class BumperController extends ChangeNotifier {
  final BumperMotion _motion;
  BumperState _state;
  bool _disposed = false;

  BumperController({required this._motion, BumperState? initial})
    : _state = initial ?? const BumperState();

  BumperState get state => _state;

  void start() => _dispatch(const Started());
  void togglePlay() => _dispatch(const PlayToggled());
  void restart() => _dispatch(const Restarted());

  /// For the timeline: the scene time it showed, and whether it plays.
  void timeShown(double ms, bool playing) =>
      _dispatch(TimeShown(ms, playing: playing));

  void _dispatch(BumperEvent event) {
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
