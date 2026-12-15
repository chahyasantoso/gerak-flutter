/// What the story remembers between frames: the chapters already shown, whether the stickman has
/// landed with a bump, and what the pointer is over. The poses themselves come from the scroll, so
/// they are not state.
final class StoryState {
  /// Chapters whose card has come in; a card comes in once.
  final Set<int> revealed;

  /// Whether the landing bump has played; it plays once.
  final bool landed;

  /// Whether the pointer is over the stickman.
  final bool rigHovered;

  /// The card the pointer is over, if any.
  final int? hoveredCard;

  const StoryState({
    this.revealed = const {},
    this.landed = false,
    this.rigHovered = false,
    this.hoveredCard,
  });

  StoryState copyWith({
    Set<int>? revealed,
    bool? landed,
    bool? rigHovered,
    int? Function()? hoveredCard,
  }) => StoryState(
    revealed: revealed ?? this.revealed,
    landed: landed ?? this.landed,
    rigHovered: rigHovered ?? this.rigHovered,
    hoveredCard: hoveredCard == null ? this.hoveredCard : hoveredCard(),
  );
}
