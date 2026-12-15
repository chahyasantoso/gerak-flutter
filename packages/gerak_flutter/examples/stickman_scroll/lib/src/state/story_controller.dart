import 'package:flutter/foundation.dart';

import '../domain/story_effect.dart';
import '../domain/story_event.dart';
import '../domain/story_machine.dart';
import '../domain/story_state.dart';
import '../motion/story_motion.dart';

/// Holds the story's state, steps the machine for each event, hands the effect to the
/// [StoryMotion] and tells listeners. It knows nothing about gerak or scrolling.
final class StoryController extends ChangeNotifier {
  final StoryMotion _motion;
  StoryState _state;
  bool _disposed = false;

  StoryController({required this._motion, StoryState? initial})
    : _state = initial ?? const StoryState();

  StoryState get state => _state;

  void chapterSeen(int index) => _dispatch(ChapterSeen(index));
  void tapRig() => _dispatch(const RigTapped());
  void hoverRig(bool over) => _dispatch(RigHover(over));
  void hoverCard(int index, bool over) => _dispatch(CardHover(index, over));

  void _dispatch(StoryEvent event) {
    if (_disposed) return;
    final step = transition(_state, event);
    if (step.effect is Unchanged) return;
    final changed = !identical(step.state, _state);
    _state = step.state;
    _motion.play(step.effect);
    if (changed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
