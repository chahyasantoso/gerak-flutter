import 'package:flutter/foundation.dart';

import '../domain/cookie.dart';
import '../domain/flavour.dart';
import '../domain/jar_event.dart';
import '../domain/jar_machine.dart';
import '../domain/jar_state.dart';
import '../motion/jar_motion.dart';

/// Holds the jar's state, steps the machine for each user action, hands the effect to [JarMotion]
/// and tells listeners when the state changed.
final class JarController extends ChangeNotifier {
  final JarMotion _motion;
  final Flavour Function() _pickFlavour;
  JarState _state;
  int _serial = 0;

  JarController({
    required this._motion,
    required this._pickFlavour,
    JarState initial = const OpenJar(),
  }) : _state = initial;

  JarState get state => _state;
  bool get isSealed => _state is SealedJar;
  bool get canAdd => _state is OpenJar && !_state.isFull;
  bool get canTake => _state is OpenJar && _state.cookies.isNotEmpty;

  void add() {
    if (!canAdd) return;
    _serial += 1;
    _dispatch(AddCookie(Cookie(id: _serial, flavour: _pickFlavour())));
  }

  void take() => _dispatch(const TakeCookie());

  void toggleLid() => _dispatch(const ToggleLid());

  void _dispatch(JarEvent event) {
    final step = transition(_state, event);
    if (identical(step.state, _state)) return;
    _state = step.state;
    _motion.play(step.effect);
    notifyListeners();
  }
}
