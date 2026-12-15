import 'chapters.dart';
import 'story_effect.dart';
import 'story_event.dart';
import 'story_state.dart';

typedef StoryStep = ({StoryState state, StoryEffect effect});

/// The story's state machine: the next state and what to show, for each event. Pure: no clock, no
/// widgets, no gerak. An event that changes nothing returns the same state and [Unchanged].
StoryStep transition(StoryState state, StoryEvent event) => switch (event) {
  ChapterSeen(:final index)
      when index >= 0 &&
          index < chapters.length &&
          !state.revealed.contains(index) =>
    _reveal(state, index),
  RigTapped() => (state: state, effect: const Gust()),
  RigHover(:final over) when over != state.rigHovered => (
    state: state.copyWith(rigHovered: over),
    effect: RigHoverChanged(over),
  ),
  CardHover(:final index, :final over)
      when over ? state.hoveredCard != index : state.hoveredCard == index =>
    (
      state: state.copyWith(hoveredCard: () => over ? index : null),
      effect: CardHoverChanged(index, over),
    ),
  _ => (state: state, effect: const Unchanged()),
};

StoryStep _reveal(StoryState state, int index) {
  final lands = index == landingChapter && !state.landed;
  return (
    state: state.copyWith(
      revealed: {...state.revealed, index},
      landed: state.landed || lands,
    ),
    effect: ChapterRevealed(index, lands: lands),
  );
}
