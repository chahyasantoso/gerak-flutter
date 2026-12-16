import 'catalogue.dart';

/// What the motion should show for a step of the machine.
sealed class ShopEffect {
  const ShopEffect();
}

/// Nothing to show.
final class Unchanged extends ShopEffect {
  const Unchanged();
}

/// The shop opens: the sign comes in and the [shown] toys land on the shelf, or, with [reduced],
/// everything is simply there.
final class Opened extends ShopEffect {
  final List<Toy> shown;
  final bool reduced;
  const Opened(this.shown, {required this.reduced});
}

/// The filter changed from showing [was] to showing [shown]. [focus] is the picked toy when the
/// filter still shows it, for the list to keep in view; null to go back to the first toy.
final class Filtered extends ShopEffect {
  final List<Toy> shown;
  final List<Toy> was;
  final String? focus;
  const Filtered(this.shown, {required this.was, this.focus});
}

/// The toy [id] was picked: it plays its move on the shelf.
final class Picked extends ShopEffect {
  final String id;
  const Picked(this.id);
}

/// The tree was tapped: it shakes, its lights chase round, and the presents hop.
final class TreeShaken extends ShopEffect {
  const TreeShaken();
}

/// The digger digs the snow at [distance] from its slew axis, in the direction [angle], as
/// [SnowTapped] gives them.
final class Dug extends ShopEffect {
  final double angle;
  final double distance;
  const Dug(this.angle, this.distance);
}

/// The shop turned to its night look ([night]) or its snowy day. The old look melts off the screen
/// from the top, as snow melts off a window.
final class LookChanged extends ShopEffect {
  final bool night;
  const LookChanged({required this.night});
}
