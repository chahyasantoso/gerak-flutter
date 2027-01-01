/// The states of an order in the theater demo.
sealed class OrderState {
  /// Base constructor.
  const OrderState();
}

/// The order is being packed with [things] items.
final class Packing extends OrderState {
  /// How many things are in the parcel.
  final int things;

  /// Creates a [Packing] state.
  const Packing(this.things);

  @override
  String toString() => 'Packing($things)';
}

/// The parcel is on its way, starting at [from] ms until [until] ms.
final class OnItsWay extends OrderState {
  /// Engine time in ms when delivery started.
  final double from;

  /// Engine time in ms when delivery arrives.
  final double until;

  /// Creates an [OnItsWay] state.
  const OnItsWay(this.from, this.until);

  @override
  String toString() => 'OnItsWay($from..$until)';
}

/// The parcel has arrived at the door.
final class AtTheDoor extends OrderState {
  /// Creates an [AtTheDoor] state.
  const AtTheDoor();

  @override
  String toString() => 'AtTheDoor';
}

/// The parcel has been received.
final class Received extends OrderState {
  /// Creates a [Received] state.
  const Received();

  @override
  String toString() => 'Received';
}

/// How long the way to the door takes, in ms.
const double _wayThere = 4000;

/// Returns the next state after [state], using [now] in ms for timed delivery.
OrderState nextOrderState(OrderState state, double now) => switch (state) {
  Packing() => OnItsWay(now, now + _wayThere),
  OnItsWay() => const AtTheDoor(),
  AtTheDoor() => const Received(),
  Received() => const Packing(3),
};

/// Returns the previous state before [state], using [now] in ms for timed delivery.
OrderState previousOrderState(OrderState state, double now) => switch (state) {
  Packing() => state,
  OnItsWay() => const Packing(3),
  AtTheDoor() => OnItsWay(now, now + _wayThere),
  Received() => const AtTheDoor(),
};
