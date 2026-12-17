import 'package:flutter_test/flutter_test.dart';
import 'package:shop/src/domain/cart.dart';
import 'package:shop/src/domain/catalogue.dart';

void main() {
  const digger = CartLine(toyId: 'digger');
  const bigRedDigger = CartLine(toyId: 'digger', colourway: 1, size: 1);

  test('an empty cart has no lines, no toys and costs nothing', () {
    const cart = Cart();
    expect(cart.isEmpty, isTrue);
    expect(cart.count, 0);
    expect(cart.subtotal, 0);
  });

  test('the same toy, colourway and size adds to one line', () {
    final cart = const Cart().add(digger).add(digger.withQuantity(2));
    expect(cart.lines, hasLength(1));
    expect(cart.lines.single.quantity, 3);
    expect(cart.count, 3);
  });

  test('another colourway or size is a line of its own, after the first', () {
    final cart = const Cart().add(digger).add(bigRedDigger);
    expect(cart.lines.map((line) => line.key), ['digger/0/0', 'digger/1/1']);
  });

  test('the subtotal prices each line in its size', () {
    final digger = toyById('digger');
    final cart = const Cart()
        .add(const CartLine(toyId: 'digger', quantity: 2))
        .add(bigRedDigger);
    expect(cart.subtotal, digger.price * 2 + digger.priceFor(1));
    expect(digger.priceFor(1), digger.price + digger.sizes[1].extra);
  });

  test('quantities stop at the maximum and 0 takes the line out', () {
    var cart = const Cart().add(digger);
    cart = cart.setQuantity(digger.key, 40);
    expect(cart.lines.single.quantity, maxQuantity);
    cart = cart.add(digger);
    expect(cart.lines.single.quantity, maxQuantity);
    cart = cart.setQuantity(digger.key, 0);
    expect(cart.isEmpty, isTrue);
  });

  test(
    'removing a line keeps the others in order; an unknown key changes nothing',
    () {
      final cart = const Cart()
          .add(digger)
          .add(const CartLine(toyId: 'top'))
          .add(bigRedDigger);
      final removed = cart.remove(digger.key);
      expect(removed.lines.map((line) => line.toyId), ['top', 'digger']);
      expect(identical(cart.remove('nope/0/0'), cart), isTrue);
    },
  );

  test('carts with the same lines are equal', () {
    expect(const Cart().add(digger), const Cart().add(digger));
    expect(const Cart().add(digger), isNot(const Cart().add(bigRedDigger)));
  });
}
