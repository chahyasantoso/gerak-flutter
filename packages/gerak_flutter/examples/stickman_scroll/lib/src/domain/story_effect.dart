/// What the motion side should show after a step of the machine.
sealed class StoryEffect {
  const StoryEffect();
}

final class Unchanged extends StoryEffect {
  const Unchanged();
}

/// Chapter [index]'s card comes in. When [lands], the stickman also lands with a bump.
final class ChapterRevealed extends StoryEffect {
  final int index;
  final bool lands;

  const ChapterRevealed(this.index, {this.lands = false});
}

/// A gust of wind: the scarf whips and the stickman hops.
final class Gust extends StoryEffect {
  const Gust();
}

/// The stickman's hover pose goes on, or hands back to the scroll.
final class RigHoverChanged extends StoryEffect {
  final bool over;

  const RigHoverChanged(this.over);
}

/// Card [index] lifts under the pointer, or settles back.
final class CardHoverChanged extends StoryEffect {
  final int index;
  final bool over;

  const CardHoverChanged(this.index, this.over);
}
