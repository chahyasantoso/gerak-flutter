import 'package:gerak/theater.dart';

import '../domain/order_state.dart';

/// Where everything of the order demo is in each state, from back to front. No widgets here, so
/// `checkStates` can go through it in plain Dart.
final List<Role<OrderState, Never>> orderRoles = [
  ringRole,
  parcelRole,
  receiptRole,
  captionRole,
];

/// One parcel is carried through all four states.
final parcelRole = Role<OrderState, Never>(
  'parcel',
  at: (state) => switch (state) {
    Packing() => const {'x': -64, 'scale': .92, 'rotate': -4},
    OnItsWay() => const {'y': -8},
    AtTheDoor() => const {'x': 64, 'y': 4, 'scale': 1.04, 'rotate': 3},
    Received() => const {'y': 14, 'scale': 1.2},
  },
  go: (_, to) => to is Received ? Go.bounce : Go.settle,
);

/// The receipt is torn off for good when the parcel sets out.
final receiptRole = Role<OrderState, Never>(
  'receipt',
  at: (state) => switch (state) {
    Packing() => const {'x': 44, 'y': -58, 'rotate': 4},
    OnItsWay() || AtTheDoor() || Received() => null,
  },
  away: const {'y': -88, 'opacity': 0},
  leaves: (_, _) => const Off({
    'y': 80,
    'rotate': 30,
    'opacity': 0,
  }, Glide(360, ease: Eases.cubicIn)),
);

/// Time fills the ring while the parcel is on its way. Each way has a ring of its own, so the old
/// one leaves for good: called back, it would jump to where the new way begins.
final ringRole = Role<OrderState, Never>(
  'ring',
  at: (state) => switch (state) {
    OnItsWay() => const {'y': -8},
    Packing() || AtTheDoor() || Received() => null,
  },
  away: const {'scale': .8, 'opacity': 0},
  leaves: (_, _) => const Off({'scale': .8, 'opacity': 0}, Glide(200)),
  timed: (state, now) => switch (state) {
    OnItsWay(:final from, :final until) => {
      'full': ((now - from) / (until - from)).clamp(0, 1),
    },
    Packing() || AtTheDoor() || Received() => null,
  },
);

/// The line that says where the order is.
final captionRole = Role<OrderState, Never>(
  'caption',
  at: (_) => const {'y': 92},
);
