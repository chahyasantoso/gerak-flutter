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

/// The toy [id] was picked: it hops on the shelf and the list brings its card into view.
final class Picked extends ShopEffect {
  final String id;
  const Picked(this.id);
}
