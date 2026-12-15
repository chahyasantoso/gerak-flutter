import 'package:flutter/foundation.dart';

import '../domain/blocks_event.dart';
import '../domain/blocks_machine.dart';
import '../domain/blocks_state.dart';
import '../domain/layout.dart';
import '../motion/blocks_motion.dart';

/// Holds the demo's state, steps the machine for each user action, hands the effect to the
/// [BlocksMotion] and tells listeners when the state changed. It knows nothing about gerak.
final class BlocksController extends ChangeNotifier {
  final BlocksMotion _motion;
  BlocksState _state;
  Object? _loadError;

  BlocksController({required this._motion, int count = 6})
    : _state = Loading(count);

  BlocksState get state => _state;
  bool get isLoading => _state is Loading;

  /// Why the 3D engine could not load, such as Flutter GPU being off; null while all is well.
  Object? get loadError => _loadError;

  Layout? get layout => switch (_state) {
    Showing(:final layout) => layout,
    Loading() => null,
  };

  int? get picked => switch (_state) {
    Showing(:final picked) => picked,
    Loading() => null,
  };

  /// Loads the scene, then lets the blocks fall in.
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

  void arrange(Layout layout) => _dispatch(Arrange(layout));
  void pickNext() => _dispatch(const PickNext());
  void drop() => _dispatch(const Drop());

  void _dispatch(BlocksEvent event) {
    final step = transition(_state, event);
    if (identical(step.state, _state)) return;
    _state = step.state;
    _motion.play(step.effect);
    notifyListeners();
  }
}
