import 'dart:math';

import 'package:flutter/foundation.dart';

import '../domain/list_item.dart';
import '../domain/lists_event.dart';
import '../domain/lists_machine.dart';
import '../domain/lists_state.dart';
import '../motion/lists_motion.dart';

/// Holds the demo's state, steps the machine for each event, hands the effect to the [ListsMotion]
/// and tells listeners. The motion may send events back, such as an exit ending, through the same
/// path. It knows nothing about gerak.
final class ListsController extends ChangeNotifier {
  final ListsMotion _motion;
  final Random _random;
  ListsState _state;
  bool _disposed = false;

  ListsController({required this._motion, ListsState? initial, Random? random})
    : _state = initial ?? ListsState.initial(),
      _random = random ?? Random();

  ListsState get state => _state;
  Section get section => _state.section;
  List<ListItem> get items => _state.items;

  /// Whether item [id] is on its way out, so it takes no more taps.
  bool isLeaving(int id) => _state.leaving.contains(id);

  void show(Section section) => _dispatch(ShowSection(section));
  void add() => _dispatch(const AddItem());
  void remove(int id) => _dispatch(RemoveItem(id));
  void shuffle() => _dispatch(ShuffleItems(_random.nextInt(1 << 31)));

  void _dispatch(ListsEvent event) {
    // An exit can end after the app is gone.
    if (_disposed) return;
    final step = transition(_state, event);
    if (identical(step.state, _state)) return;
    _state = step.state;
    _motion.play(step.effect, _dispatch);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
