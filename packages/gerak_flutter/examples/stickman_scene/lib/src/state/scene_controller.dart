import 'package:flutter/foundation.dart';

import '../domain/scene_effect.dart';
import '../domain/scene_event.dart';
import '../domain/scene_machine.dart';
import '../domain/scene_state.dart';
import '../motion/scene_motion.dart';

/// Holds the scene's state, steps the machine for each event, hands the effect to the
/// [SceneMotion] and tells listeners when the state changed. It knows nothing about gerak.
final class SceneController extends ChangeNotifier {
  final SceneMotion _motion;
  SceneState _state;
  bool _disposed = false;

  SceneController({required this._motion, SceneState? initial})
    : _state = initial ?? const SceneState();

  SceneState get state => _state;

  void start() => _dispatch(const Started());
  void togglePlay() => _dispatch(const PlayToggled());
  void restart() => _dispatch(const Restarted());

  /// For the timeline: the scene time it showed, and whether it plays.
  void timeShown(double ms, bool playing) =>
      _dispatch(TimeShown(ms, playing: playing));

  void _dispatch(SceneEvent event) {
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
