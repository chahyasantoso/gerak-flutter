/// What can happen in the story, from the reader or from the scroll.
sealed class StoryEvent {
  const StoryEvent();
}

/// Chapter [index] came far enough into view to count as seen.
final class ChapterSeen extends StoryEvent {
  final int index;

  const ChapterSeen(this.index);
}

/// The reader tapped the stickman.
final class RigTapped extends StoryEvent {
  const RigTapped();
}

/// The pointer went onto the stickman, or left it.
final class RigHover extends StoryEvent {
  final bool over;

  const RigHover(this.over);
}

/// The pointer went onto card [index], or left it.
final class CardHover extends StoryEvent {
  final int index;
  final bool over;

  const CardHover(this.index, this.over);
}
