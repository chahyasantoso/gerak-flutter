import 'package:flutter_test/flutter_test.dart';
import 'package:shop/src/domain/cart.dart';
import 'package:shop/src/domain/checkout.dart';

void main() {
  final today = DateTime(2026, 12, 16);
  String? problem(Field field, String value) =>
      problemOf(field, value, today: today);

  test('card numbers pass the Luhn check, and show in groups of four', () {
    expect(luhn(testCardNumber), isTrue);
    expect(luhn('4242424242424241'), isFalse);
    expect(luhn('79927398713'), isTrue);
    expect(luhn(''), isFalse);
    expect(luhn('4242 4242'), isFalse, reason: 'digits only');
    expect(cardGroups(testCardNumber), '4242 4242 4242 4242');
    expect(cardGroups('42424'), '4242 4');
    expect(cardGroups(''), '');
  });

  test('each field says what is wrong with it', () {
    expect(problem(Field.name, '  '), 'Enter your name');
    expect(problem(Field.name, 'Ada'), isNull);
    expect(problem(Field.postcode, 'AB1 2CD'), isNull);
    expect(problem(Field.postcode, '12345'), isNull);
    expect(problem(Field.postcode, '1'), 'Use letters and digits');
    expect(problem(Field.postcode, ''), 'Enter your postcode');
    expect(problem(Field.cardNumber, '4242 4242 4242 4242'), isNull);
    expect(problem(Field.cardNumber, '4242'), 'A card number has 16 digits');
    expect(
      problem(Field.cardNumber, '4242424242424241'),
      'Check the card number',
    );
    expect(
      problem(Field.expiry, '12/26'),
      isNull,
      reason: 'to the end of its month',
    );
    expect(problem(Field.expiry, '11/26'), 'This card has expired');
    expect(problem(Field.expiry, '01/30'), isNull);
    expect(problem(Field.expiry, '13/27'), 'Use MM/YY');
    expect(problem(Field.expiry, '1227'), 'Use MM/YY');
    expect(problem(Field.cvv, '123'), isNull);
    expect(problem(Field.cvv, '12'), 'The 3 digits on the back');
    expect(problem(Field.cvv, '12a'), 'The 3 digits on the back');
    expect(problem(Field.giftNote, ''), isNull, reason: 'a note is not needed');
    expect(problem(Field.giftNote, 'x' * (giftNoteLength + 1)), isNotNull);
  });

  test('a step lists its problems in order; the note only with gift wrap', () {
    const empty = CheckoutForm();
    expect(problemsOf(empty, CheckoutStep.delivery, today: today).keys, [
      Field.name,
      Field.address,
      Field.town,
      Field.postcode,
    ]);
    expect(problemsOf(empty, CheckoutStep.payment, today: today).keys, [
      Field.cardNumber,
      Field.cardName,
      Field.expiry,
      Field.cvv,
    ]);
    expect(problemsOf(empty, CheckoutStep.review, today: today), isEmpty);
    final wrapped = empty
        .copyWith(giftWrap: true)
        .withValue(Field.giftNote, 'x' * 200);
    expect(
      problemsOf(wrapped, CheckoutStep.delivery, today: today).keys,
      contains(Field.giftNote),
    );
  });

  test('the total adds the delivery and the gift wrap', () {
    const cart = Cart([CartLine(toyId: 'digger'), CartLine(toyId: 'robot')]);
    const form = CheckoutForm();
    expect(totalOf(cart, form), cart.subtotal + Delivery.sleigh.price);
    expect(
      totalOf(cart, form.copyWith(delivery: Delivery.reindeer, giftWrap: true)),
      cart.subtotal + giftWrapPrice,
    );
  });

  test('the same order has the same made-up number', () {
    const cart = Cart([CartLine(toyId: 'digger', quantity: 2)]);
    final form = const CheckoutForm().withValue(Field.name, 'Ada');
    final number = orderNumberOf(cart, form);
    expect(number, matches(RegExp(r'^TB-[A-Z2-9]{6}$')));
    expect(orderNumberOf(cart, form), number);
    expect(
      orderNumberOf(cart, form.withValue(Field.name, 'Grace')),
      isNot(number),
    );
  });
}
