import 'package:flutter/foundation.dart';

import '../domain/helix_event.dart';
import '../domain/helix_machine.dart';
import '../domain/helix_state.dart';
import '../motion/helix_motion.dart';

/// Holds the helix's state, steps the machine for each user action, hands the effect to the
/// [HelixMotion] and tells listeners when the state changed. It knows nothing about gerak.
final class HelixController extends ChangeNotifier {
  final HelixMotion _motion;
  HelixState _state;

  HelixController({required this._motion, required int count})
    : _state = Browsing(count);

  HelixState get state => _state;
  int get count => _state.count;
  bool get isTouring => _state is Touring;

  /// The card nearest the front while browsing, or the card the tour started from.
  int get focused => switch (_state) {
    final Browsing browsing => browsing.focused,
    Touring(:final resume) => resume.toInt(),
  };

  bool get canStepBack => !isTouring && focused > 0;
  bool get canStepOn => !isTouring && focused < count - 1;

  void dragBy(double items) => _dispatch(DragBy(items));
  void release(double itemsPerSecond) => _dispatch(Release(itemsPerSecond));
  void focus(int index) => _dispatch(Focus(index));
  void stepBy(int by) => _dispatch(StepBy(by));
  void toggleTour() => _dispatch(const ToggleTour());

  void _dispatch(HelixEvent event) {
    final step = transition(_state, event);
    if (identical(step.state, _state)) return;
    final changed = focused;
    final wasTouring = isTouring;
    _state = step.state;
    _motion.play(step.effect);
    // A drag moves the target every frame; tell the widgets only when what they show changes.
    if (focused != changed || isTouring != wasTouring) notifyListeners();
  }
}
