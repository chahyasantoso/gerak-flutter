/// Where the helix is: browsed by hand toward [target], or touring on its timeline.
sealed class HelixState {
  /// How many cards the list has.
  final int count;

  const HelixState(this.count);
}

/// The user turns the helix. [target] is the spin it is heading for, in items: 2.0 puts card 2 at
/// the front. While dragging it can sit between cards and a little past either end.
final class Browsing extends HelixState {
  final double target;
  const Browsing(super.count, {this.target = 0});

  /// The card nearest the front.
  int get focused => target.round().clamp(0, count - 1);
}

/// The timeline plays the helix through one turn; browsing resumes at [resume].
final class Touring extends HelixState {
  final double resume;
  const Touring(super.count, {required this.resume});
}
