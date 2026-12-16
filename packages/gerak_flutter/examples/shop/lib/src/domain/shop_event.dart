import 'catalogue.dart';

/// Something that happened in the shop: the user's taps, the shop opening, or the phone's own
/// light or dark setting changing.
sealed class ShopEvent {
  const ShopEvent();
}

/// The shop opened.
final class Started extends ShopEvent {
  const Started();
}

/// A chip was tapped: [filter] is its category, or null for All.
final class FilterChosen extends ShopEvent {
  final ToyCategory? filter;
  const FilterChosen(this.filter);
}

/// A toy was tapped, on the shelf or in the list.
final class ToyPicked extends ShopEvent {
  final String id;
  const ToyPicked(this.id);
}

/// The Christmas tree on the shelf was tapped.
final class TreeTapped extends ShopEvent {
  const TreeTapped();
}

/// The snow on the floor beside the digger was tapped, at [distance] from the digger's slew axis
/// in the direction [angle] (degrees: 0 along its arm at rest, -90 towards its front).
final class SnowTapped extends ShopEvent {
  final double angle;
  final double distance;
  const SnowTapped(this.angle, this.distance);
}

/// The sun or moon button in the top bar was tapped: the shop turns from night to day or back.
final class LookToggled extends ShopEvent {
  const LookToggled();
}

/// The phone's own setting changed while the shop was open: [night] is true for dark.
final class PhoneLookChanged extends ShopEvent {
  final bool night;
  const PhoneLookChanged(this.night);
}
