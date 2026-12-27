import 'cart.dart';
import 'catalogue.dart';
import 'checkout.dart';
import 'shop_effect.dart';
import 'shop_event.dart';
import 'shop_state.dart';

/// The next state and the effect to show, for [event] in [state]. Pure: no clock, no Flutter.
({ShopState state, ShopEffect effect}) transition(
  ShopState state,
  ShopEvent event,
) {
  switch (event) {
    case Started():
      if (state.started) return (state: state, effect: const Unchanged());
      return (
        state: state.copyWith(started: true),
        effect: Opened(state.shown, reduced: state.reduced),
      );
    case FilterChosen(:final filter):
      if (filter == state.filter) {
        return (state: state, effect: const Unchanged());
      }
      final shown = toysIn(filter);
      // A picked toy the new filter hides is no longer picked.
      final keepsPick = shown.any((toy) => toy.id == state.picked);
      return (
        state: state.copyWith(
          filter: filter,
          picked: keepsPick ? state.picked : null,
        ),
        effect: Filtered(
          shown,
          was: state.shown,
          focus: keepsPick ? state.picked : null,
        ),
      );
    case ToyPicked(:final id):
      // Only a toy the filter shows can be picked: the others are down in the shelf.
      if (!state.shown.any((toy) => toy.id == id)) {
        return (state: state, effect: const Unchanged());
      }
      // Picking the same toy again plays it again.
      return (
        state: state.picked == id ? state : state.copyWith(picked: id),
        effect: Picked(id),
      );
    case TreeTapped():
      if (!state.started) return (state: state, effect: const Unchanged());
      return (state: state, effect: const TreeShaken());
    case SnowTapped(:final angle, :final distance):
      // Only a digger on the shelf can dig.
      if (!state.started || !state.shown.any((toy) => toy.id == 'digger')) {
        return (state: state, effect: const Unchanged());
      }
      return (state: state, effect: Dug(angle, distance));
    case LookToggled():
      return (
        state: state.copyWith(night: !state.night),
        effect: LookChanged(night: !state.night),
      );
    case PhoneLookChanged(:final night):
      if (night == state.night) {
        return (state: state, effect: const Unchanged());
      }
      return (
        state: state.copyWith(night: night),
        effect: LookChanged(night: night),
      );
    case ProductOpened(:final id):
      // One page at a time, for a toy the shelf shows, and not under the sack's page.
      if (!state.started ||
          state.sack ||
          state.open != null ||
          !state.shown.any((toy) => toy.id == id)) {
        return (state: state, effect: const Unchanged());
      }
      return (
        state: state.copyWith(picked: id, open: id, feature: null),
        effect: ProductOpen(
          id,
          colourway: state.colourwayOf(id),
          size: state.sizeOf(id),
        ),
      );
    case ProductClosed():
      final id = state.open;
      // The sack's page over it closes first.
      if (id == null || state.sack) {
        return (state: state, effect: const Unchanged());
      }
      return (
        state: state.copyWith(open: null, feature: null),
        effect: ProductClose(id),
      );
    case ColourChosen(:final index):
      final toy = _openToy(state);
      if (toy == null ||
          index < 0 ||
          index >= toy.colourways.length ||
          index == state.colourwayOf(toy.id)) {
        return (state: state, effect: const Unchanged());
      }
      return (
        state: state.copyWith(colourways: {...state.colourways, toy.id: index}),
        effect: Repainted(toy.id, toy.colourways[index].rgb),
      );
    case SizeChosen(:final index):
      final toy = _openToy(state);
      if (toy == null ||
          index < 0 ||
          index >= toy.sizes.length ||
          index == state.sizeOf(toy.id)) {
        return (state: state, effect: const Unchanged());
      }
      return (
        state: state.copyWith(sizes: {...state.sizes, toy.id: index}),
        effect: Resized(toy.id, index),
      );
    case FeatureChosen(:final index):
      final toy = _openToy(state);
      if (toy == null || index < 0 || index >= toy.features.length) {
        return (state: state, effect: const Unchanged());
      }
      // The same feature again turns the toy to it again.
      return (
        state: state.feature == index ? state : state.copyWith(feature: index),
        effect: FeatureShown(toy.id, index),
      );
    case AddedToBag():
      final toy = _openToy(state);
      if (toy == null || state.sack) {
        return (state: state, effect: const Unchanged());
      }
      final line = CartLine(
        toyId: toy.id,
        colourway: state.colourwayOf(toy.id),
        size: state.sizeOf(toy.id),
      );
      final cart = state.cart.add(line);
      // A line already at its most stays as it is.
      if (cart == state.cart) return (state: state, effect: const Unchanged());
      return (
        state: state.copyWith(cart: cart),
        effect: Bagged(
          toy.id,
          rgb: toy.colourways[line.colourway].rgb,
          count: cart.count,
        ),
      );
    case SackOpened():
      if (!state.started || state.sack) {
        return (state: state, effect: const Unchanged());
      }
      return (
        state: state.copyWith(sack: true, takenOut: null),
        effect: SackOpen(overProduct: state.open != null),
      );
    case SackClosed():
      // The checkout over it closes first.
      if (!state.sack || state.checkout != null) {
        return (state: state, effect: const Unchanged());
      }
      return (
        state: state.copyWith(sack: false, takenOut: null),
        effect: const SackClose(),
      );
    case QuantityChosen(:final key, :final quantity):
      return _recount(state, key, quantity);
    case LineRemoved(:final key):
      return _recount(state, key, 0);
    case LineRestored():
      final takenOut = state.takenOut;
      if (!state.sack || state.checkout != null || takenOut == null) {
        return (state: state, effect: const Unchanged());
      }
      final (:line, :index) = takenOut;
      final cart = state.cart.restore(line, index);
      return (
        state: state.copyWith(cart: cart, takenOut: null),
        effect: Rebagged(
          line.key,
          index: index,
          count: cart.count,
          subtotal: cart.subtotal,
        ),
      );
    case CheckoutOpened(:final today):
      if (!state.sack || state.checkout != null || state.cart.isEmpty) {
        return (state: state, effect: const Unchanged());
      }
      final checkout = Checkout(today: today, form: state.form);
      return (
        state: state.copyWith(checkout: checkout, takenOut: null),
        effect: CheckoutOpen(total: totalOf(state.cart, state.form)),
      );
    case CheckoutBack():
      // Back while the QRIS code shows takes the code away, unpaid.
      if (state.checkout?.scanning ?? false) {
        return transition(state, const QrisCancelled());
      }
      final checkout = _filling(state);
      if (checkout == null) return (state: state, effect: const Unchanged());
      if (checkout.step != CheckoutStep.delivery) {
        final back = CheckoutStep.values[checkout.step.index - 1];
        return (
          state: state.copyWith(checkout: checkout.copyWith(step: back)),
          effect: StepTo(back, from: checkout.step),
        );
      }
      return (
        state: state.copyWith(checkout: null, form: checkout.form),
        effect: const CheckoutClose(),
      );
    case CheckoutClosed():
      final checkout = _filling(state);
      if (checkout == null) return (state: state, effect: const Unchanged());
      return (
        state: state.copyWith(checkout: null, form: checkout.form),
        effect: const CheckoutClose(),
      );
    case StepChosen(:final step):
      final checkout = _filling(state);
      if (checkout == null || step == checkout.step) {
        return (state: state, effect: const Unchanged());
      }
      if (step.index > checkout.step.index) {
        final stuck = _stuck(state, checkout, before: step);
        if (stuck != null) return stuck;
      }
      return (
        state: state.copyWith(checkout: checkout.copyWith(step: step)),
        effect: StepTo(step, from: checkout.step),
      );
    case FieldChanged(:final field, :final value):
      final checkout = _filling(state);
      if (checkout == null) return (state: state, effect: const Unchanged());
      final form = checkout.form.withValue(field, value);
      if (form == checkout.form) {
        return (state: state, effect: const Unchanged());
      }
      // A problem shown goes as soon as the field is right; none shows while typing before.
      final problems = {...checkout.problems};
      if (problems.containsKey(field)) {
        final problem = problemOf(field, value, today: checkout.today);
        if (problem == null) {
          problems.remove(field);
        } else {
          problems[field] = problem;
        }
      }
      return (
        state: state.copyWith(
          checkout: checkout.copyWith(form: form, problems: problems),
        ),
        effect: const Unchanged(),
      );
    case DeliveryChosen(:final delivery):
      final checkout = _filling(state);
      if (checkout == null || checkout.form.delivery == delivery) {
        return (state: state, effect: const Unchanged());
      }
      final form = checkout.form.copyWith(delivery: delivery);
      return (
        state: state.copyWith(checkout: checkout.copyWith(form: form)),
        effect: Retotalled(total: totalOf(state.cart, form)),
      );
    case GiftWrapChosen(:final on):
      final checkout = _filling(state);
      if (checkout == null || checkout.form.giftWrap == on) {
        return (state: state, effect: const Unchanged());
      }
      final form = checkout.form.copyWith(giftWrap: on);
      return (
        state: state.copyWith(
          checkout: checkout.copyWith(
            form: form,
            problems: {...checkout.problems}..remove(Field.giftNote),
          ),
        ),
        effect: Retotalled(total: totalOf(state.cart, form)),
      );
    case PayByChosen(:final payBy):
      final checkout = _filling(state);
      if (checkout == null || checkout.form.payBy == payBy) {
        return (state: state, effect: const Unchanged());
      }
      return (
        state: state.copyWith(
          checkout: checkout.copyWith(
            form: checkout.form.copyWith(payBy: payBy),
            // The card's problems go with its fields.
            problems: {...checkout.problems}
              ..removeWhere((field, _) => field.step == CheckoutStep.payment),
          ),
        ),
        effect: PayChosen(payBy),
      );
    case OrderPlaced():
      final checkout = _filling(state);
      if (checkout == null || checkout.step != CheckoutStep.review) {
        return (state: state, effect: const Unchanged());
      }
      final stuck = _stuck(state, checkout, before: CheckoutStep.review);
      if (stuck != null) return stuck;
      if (checkout.form.payBy == PayBy.qris) {
        return (
          state: state.copyWith(checkout: checkout.copyWith(scanning: true)),
          effect: const QrisShown(),
        );
      }
      return (
        state: state.copyWith(checkout: checkout.copyWith(placing: true)),
        effect: const Placing(),
      );
    case QrisPaid():
      final checkout = state.checkout;
      if (checkout == null || !checkout.scanning) {
        return (state: state, effect: const Unchanged());
      }
      return (
        state: state.copyWith(
          checkout: checkout.copyWith(scanning: false, placing: true),
        ),
        effect: const QrisPaidShown(),
      );
    case QrisCancelled():
      final checkout = state.checkout;
      if (checkout == null || !checkout.scanning) {
        return (state: state, effect: const Unchanged());
      }
      return (
        state: state.copyWith(checkout: checkout.copyWith(scanning: false)),
        effect: const QrisGone(),
      );
    case OrderConfirmed():
      final checkout = state.checkout;
      if (checkout == null || !checkout.placing) {
        return (state: state, effect: const Unchanged());
      }
      final number = orderNumberOf(state.cart, checkout.form);
      return (
        state: state.copyWith(
          checkout: checkout.copyWith(placing: false, order: number),
        ),
        effect: Placed(
          number,
          count: state.cart.count,
          total: totalOf(state.cart, checkout.form),
        ),
      );
    case OrderFinished():
      final checkout = state.checkout;
      if (checkout?.order == null) {
        return (state: state, effect: const Unchanged());
      }
      // The address and how to pay stay for the next order; the card, the note and the wrap do
      // not.
      final kept = checkout!.form;
      final form = CheckoutForm(
        values: {
          for (final field in Field.values)
            if (field.step == CheckoutStep.delivery && field != Field.giftNote)
              field: kept[field],
        },
        delivery: kept.delivery,
        payBy: kept.payBy,
      );
      return (
        state: state.copyWith(
          cart: const Cart(),
          sack: false,
          open: null,
          feature: null,
          checkout: null,
          form: form,
        ),
        effect: OrderClose(overProduct: state.open != null),
      );
  }
}

/// The checkout while it is being filled in: null when it is closed, its QRIS code shows, its
/// order is being placed, or it was placed.
Checkout? _filling(ShopState state) {
  final checkout = state.checkout;
  if (checkout == null ||
      checkout.scanning ||
      checkout.placing ||
      checkout.order != null) {
    return null;
  }
  return checkout;
}

/// The first step from the checkout's own up to [before] that has problems, shown with them and
/// its fields shaking; null when every one of those steps is right.
({ShopState state, ShopEffect effect})? _stuck(
  ShopState state,
  Checkout checkout, {
  required CheckoutStep before,
}) {
  for (final step in CheckoutStep.values) {
    if (step.index >= before.index) break;
    final problems = problemsOf(checkout.form, step, today: checkout.today);
    if (problems.isEmpty) continue;
    final shown = {...checkout.problems}
      ..removeWhere((field, _) => field.step == step)
      ..addAll(problems);
    return (
      state: state.copyWith(
        checkout: checkout.copyWith(step: step, problems: shown),
      ),
      effect: Shaken(step, from: checkout.step, fields: problems.keys.toList()),
    );
  }
  return null;
}

/// Sets the sack's line [key] to [quantity], or takes it out at 0 or less. Only on the sack's
/// page, and only for a line the sack holds.
({ShopState state, ShopEffect effect}) _recount(
  ShopState state,
  String key,
  int quantity,
) {
  final index = state.cart.lines.indexWhere((line) => line.key == key);
  // Not while the checkout is open over the sack's page.
  if (!state.sack || state.checkout != null || index < 0) {
    return (state: state, effect: const Unchanged());
  }
  final cart = state.cart.setQuantity(key, quantity);
  if (cart == state.cart) return (state: state, effect: const Unchanged());
  final next = state.copyWith(cart: cart);
  final line = cart.lineOf(key);
  if (line == null) {
    return (
      state: next.copyWith(
        takenOut: (line: state.cart.lines[index], index: index),
      ),
      effect: Unbagged(
        key,
        index: index,
        count: cart.count,
        subtotal: cart.subtotal,
      ),
    );
  }
  return (
    state: next,
    effect: Recounted(
      key,
      quantity: line.quantity,
      count: cart.count,
      subtotal: cart.subtotal,
    ),
  );
}

/// The toy whose product page is open, or null.
Toy? _openToy(ShopState state) {
  final id = state.open;
  return id == null ? null : toyById(id);
}
