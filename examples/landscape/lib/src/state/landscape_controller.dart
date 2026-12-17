import 'package:flutter/foundation.dart';

import '../domain/landscape_event.dart';
import '../domain/landscape_machine.dart';
import '../domain/landscape_state.dart';
import '../motion/landscape_motion.dart';

/// Holds the scene's state, steps the machine for each pointer event, and hands every effect to
/// [motion]. Notifies only when the state changes, so a parallax move rebuilds nothing.
final class LandscapeController extends ChangeNotifier {
  final LandscapeMotion motion;
  LandscapeState _state;

  LandscapeController({
    required this.motion,
    LandscapeState initial = const LandscapeState(),
  }) : _state = initial;

  LandscapeState get state => _state;

  void handle(LandscapeEvent event) {
    final (next, effects) = transition(_state, event);
    effects.forEach(motion.play);
    if (next == _state) return;
    _state = next;
    notifyListeners();
  }

  void moved(double x, double y) => handle(PointerMoved(x, y));
  void pressed(double x, double y) => handle(PointerPressed(x, y));
  void released() => handle(const PointerReleased());
}
