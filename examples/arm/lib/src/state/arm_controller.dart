import 'package:flutter/foundation.dart';

import '../domain/arm_event.dart';
import '../domain/arm_machine.dart';
import '../domain/arm_state.dart';
import '../domain/spot.dart';
import '../motion/arm_motion.dart';

/// Holds the demo's state, steps the machine for each user action, hands the effect to the
/// [ArmMotion] and tells listeners when the state changed. It knows nothing about gerak.
final class ArmController extends ChangeNotifier {
  final ArmMotion _motion;
  ArmState _state = const Loading();
  Object? _loadError;

  ArmController({required this._motion});

  ArmState get state => _state;
  bool get isLoading => _state is Loading;
  bool get isWandering => _state is Wandering;

  /// Why the 3D engine or the model could not load; null while all is well.
  Object? get loadError => _loadError;

  /// The spot the ball is held at, or null while it wanders or loads.
  Spot? get spot => switch (_state) {
    Holding(:final spot) => spot,
    _ => null,
  };

  /// Loads the scene and the model, then brings the arm in.
  Future<void> start() async {
    try {
      await _motion.load();
    } catch (error) {
      _loadError = error;
      notifyListeners();
      return;
    }
    _dispatch(const Loaded());
  }

  void reachFor(Spot spot) => _dispatch(ReachFor(spot));

  /// Sends the ball to [x], [y] in the arm's plane; a point out of reach is brought into reach.
  void reachTo(double x, double y) => _dispatch(ReachTo(x, y));
  void wander() => _dispatch(const Wander());

  void _dispatch(ArmEvent event) {
    final step = transition(_state, event);
    if (identical(step.state, _state)) return;
    _state = step.state;
    _motion.play(step.effect);
    notifyListeners();
  }
}
