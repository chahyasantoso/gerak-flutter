import 'package:flutter_test/flutter_test.dart';
import 'package:shop/src/domain/cart.dart';
import 'package:shop/src/domain/catalogue.dart';
import 'package:shop/src/domain/checkout.dart';
import 'package:shop/src/domain/qris.dart';
import 'package:shop/src/domain/shop_effect.dart';
import 'package:shop/src/domain/shop_event.dart';
import 'package:shop/src/domain/shop_machine.dart';
import 'package:shop/src/domain/shop_state.dart';

void main() {
  group('catalogue', () {
    test('has five toys with unique ids, each with colourways and sizes', () {
      expect(catalogue, hasLength(5));
      expect(catalogue.map((toy) => toy.id).toSet(), hasLength(5));
      for (final toy in catalogue) {
        expect(toy.colourways, isNotEmpty, reason: toy.id);
        expect(toy.sizes.first.extra, 0, reason: toy.id);
      }
    });

    test("each category's toys stand side by side on the shelf", () {
      for (final category in ToyCategory.values) {
        final at = [
          for (final (i, toy) in catalogue.indexed)
            if (toy.category == category) i,
        ];
        expect(at, isNotEmpty, reason: category.name);
        expect(at.last - at.first, at.length - 1, reason: category.name);
      }
    });

    test('prices read as rupiah, a dot between each three digits', () {
      expect(formatPrice(349000), 'Rp349.000');
      expect(formatPrice(1126000), 'Rp1.126.000');
      expect(formatPrice(25000), 'Rp25.000');
      expect(formatPrice(900), 'Rp900');
      expect(formatPrice(0), 'Rp0');
    });

    test('every toy has three features, each with a line about it', () {
      for (final toy in catalogue) {
        expect(toy.features, hasLength(3), reason: toy.id);
        expect(
          toy.features.map((f) => f.label).toSet(),
          hasLength(3),
          reason: toy.id,
        );
        for (final feature in toy.features) {
          expect(feature.detail, isNotEmpty, reason: feature.label);
        }
      }
    });

    test('an unknown id throws', () {
      expect(() => toyById('kite'), throwsStateError);
    });
  });

  group('transition', () {
    test('starting opens the shop once, with every toy', () {
      final first = transition(const ShopState(), const Started());
      expect(first.state.started, isTrue);
      final opened = first.effect as Opened;
      expect(opened.shown, catalogue);
      expect(opened.reduced, isFalse);
      final again = transition(first.state, const Started());
      expect(again.effect, isA<Unchanged>());
      expect(identical(again.state, first.state), isTrue);
    });

    test('with reduced motion the shop opens still', () {
      final step = transition(const ShopState(reduced: true), const Started());
      expect((step.effect as Opened).reduced, isTrue);
    });

    test(
      'a chip filters the shelf, and the same chip again changes nothing',
      () {
        final step = transition(
          const ShopState(started: true),
          const FilterChosen(ToyCategory.classics),
        );
        expect(step.state.filter, ToyCategory.classics);
        final filtered = step.effect as Filtered;
        expect(filtered.shown.map((toy) => toy.id), ['top', 'rings']);
        expect(filtered.was, catalogue);
        expect(
          transition(
            step.state,
            const FilterChosen(ToyCategory.classics),
          ).effect,
          isA<Unchanged>(),
        );
        final all = transition(step.state, const FilterChosen(null));
        expect(all.state.filter, isNull);
        expect((all.effect as Filtered).shown, catalogue);
      },
    );

    test('a filter that hides the picked toy drops the pick, one that shows it keeps it', () {
      const state = ShopState(started: true, picked: 'top');
      expect(
        transition(
          state,
          const FilterChosen(ToyCategory.vehicles),
        ).state.picked,
        isNull,
      );
      final kept = transition(state, const FilterChosen(ToyCategory.classics));
      expect(kept.state.picked, 'top');
      expect((kept.effect as Filtered).focus, 'top');
      final dropped = transition(
        state,
        const FilterChosen(ToyCategory.vehicles),
      );
      expect((dropped.effect as Filtered).focus, isNull);
    });

    test('picking a shown toy plays it, again on a second pick', () {
      final step = transition(
        const ShopState(started: true),
        const ToyPicked('train'),
      );
      expect(step.state.picked, 'train');
      expect((step.effect as Picked).id, 'train');
      final again = transition(step.state, const ToyPicked('train'));
      expect(identical(again.state, step.state), isTrue);
      expect((again.effect as Picked).id, 'train');
    });

    test('a toy the filter hides, or an unknown one, cannot be picked', () {
      const state = ShopState(started: true, filter: ToyCategory.windUps);
      expect(
        transition(state, const ToyPicked('digger')).effect,
        isA<Unchanged>(),
      );
      expect(
        transition(state, const ToyPicked('kite')).effect,
        isA<Unchanged>(),
      );
    });

    test('a tap on the tree shakes it once the shop is open', () {
      expect(
        transition(const ShopState(), const TreeTapped()).effect,
        isA<Unchanged>(),
      );
      final step = transition(
        const ShopState(started: true),
        const TreeTapped(),
      );
      expect(step.effect, isA<TreeShaken>());
      expect(step.state.picked, isNull, reason: 'the tree is not a toy');
    });

    test('a tap on the snow digs there while the digger is on the shelf', () {
      final step = transition(
        const ShopState(started: true),
        const SnowTapped(-80, 0.6),
      );
      final dug = step.effect as Dug;
      expect((dug.angle, dug.distance), (-80, 0.6));
      const windUps = ShopState(started: true, filter: ToyCategory.windUps);
      expect(
        transition(windUps, const SnowTapped(-80, 0.6)).effect,
        isA<Unchanged>(),
      );
    });

    test('the sun or moon button turns night to day and back', () {
      const night = ShopState(started: true);
      expect(night.night, isTrue, reason: 'the shop opens at night by default');
      final day = transition(night, const LookToggled());
      expect(day.state.night, isFalse);
      expect((day.effect as LookChanged).night, isFalse);
      final back = transition(day.state, const LookToggled());
      expect(back.state.night, isTrue);
      expect((back.effect as LookChanged).night, isTrue);
    });

    test("the phone's own setting changes the look only when it differs", () {
      const night = ShopState(started: true);
      expect(
        transition(night, const PhoneLookChanged(true)).effect,
        isA<Unchanged>(),
      );
      final day = transition(night, const PhoneLookChanged(false));
      expect(day.state.night, isFalse);
      expect((day.effect as LookChanged).night, isFalse);
    });
  });

  group('the product page', () {
    const shop = ShopState(started: true);

    test('opens for a shown toy, once, and closes', () {
      final open = transition(shop, const ProductOpened('train'));
      expect(open.state.open, 'train');
      expect(open.state.picked, 'train', reason: 'opening a toy picks it');
      final effect = open.effect as ProductOpen;
      expect(effect.id, 'train');
      expect(effect.colourway, 0);
      expect(
        transition(open.state, const ProductOpened('top')).effect,
        isA<Unchanged>(),
        reason: 'one page at a time',
      );
      final closed = transition(open.state, const ProductClosed());
      expect(closed.state.open, isNull);
      expect((closed.effect as ProductClose).id, 'train');
      expect(
        transition(closed.state, const ProductClosed()).effect,
        isA<Unchanged>(),
      );
    });

    test(
      'does not open before the shop has, or for a toy the filter hides',
      () {
        expect(
          transition(const ShopState(), const ProductOpened('train')).effect,
          isA<Unchanged>(),
        );
        final classics = shop.copyWith(filter: ToyCategory.classics);
        expect(
          transition(classics, const ProductOpened('train')).effect,
          isA<Unchanged>(),
        );
      },
    );

    test(
      'a colourway repaints the toy and is kept for when it opens again',
      () {
        final open = transition(shop, const ProductOpened('top')).state;
        final teal = transition(open, const ColourChosen(1));
        expect(teal.state.colourwayOf('top'), 1);
        final repainted = teal.effect as Repainted;
        expect(repainted.id, 'top');
        expect(repainted.rgb, toyById('top').colourways[1].rgb);
        expect(
          transition(teal.state, const ColourChosen(1)).effect,
          isA<Unchanged>(),
          reason: 'the same colour again',
        );
        expect(
          transition(teal.state, const ColourChosen(9)).effect,
          isA<Unchanged>(),
        );
        final closed = transition(teal.state, const ProductClosed()).state;
        expect(
          transition(closed, const ColourChosen(2)).effect,
          isA<Unchanged>(),
          reason: 'only on an open page',
        );
        final again = transition(closed, const ProductOpened('top'));
        expect((again.effect as ProductOpen).colourway, 1);
      },
    );

    test('a size resizes the toy and prices the bag line', () {
      final open = transition(shop, const ProductOpened('digger')).state;
      final large = transition(open, const SizeChosen(1));
      expect(large.state.sizeOf('digger'), 1);
      expect((large.effect as Resized).size, 1);
      final bagged = transition(large.state, const AddedToBag());
      final line = bagged.state.cart.lines.single;
      expect(line.toyId, 'digger');
      expect(line.size, 1);
      expect(line.total, toyById('digger').priceFor(1));
      expect((bagged.effect as Bagged).count, 1);
      final twice = transition(bagged.state, const AddedToBag());
      expect(twice.state.cart.lines.single.quantity, 2);
      expect((twice.effect as Bagged).count, 2);
    });

    test('a feature turns the toy to it, again on a second tap', () {
      final open = transition(shop, const ProductOpened('robot')).state;
      final key = transition(open, const FeatureChosen(0));
      expect(key.state.feature, 0);
      expect((key.effect as FeatureShown).index, 0);
      final again = transition(key.state, const FeatureChosen(0));
      expect(identical(again.state, key.state), isTrue);
      expect(again.effect, isA<FeatureShown>());
      expect(
        transition(key.state, const FeatureChosen(3)).effect,
        isA<Unchanged>(),
      );
      final closed = transition(key.state, const ProductClosed()).state;
      expect(closed.feature, isNull);
    });
  });

  group('the sack', () {
    const shop = ShopState(started: true);

    // A shop with a large digger and a robot in the sack, its page shut.
    ShopState filled() {
      var state = transition(shop, const ProductOpened('digger')).state;
      state = transition(state, const SizeChosen(1)).state;
      state = transition(state, const AddedToBag()).state;
      state = transition(state, const ProductClosed()).state;
      state = transition(state, const ProductOpened('robot')).state;
      state = transition(state, const AddedToBag()).state;
      return transition(state, const ProductClosed()).state;
    }

    test('opens over the shop front or a product page, once', () {
      final front = transition(shop, const SackOpened());
      expect(front.state.sack, isTrue);
      expect((front.effect as SackOpen).overProduct, isFalse);
      expect(
        transition(front.state, const SackOpened()).effect,
        isA<Unchanged>(),
      );
      final page = transition(shop, const ProductOpened('top')).state;
      final over = transition(page, const SackOpened());
      expect((over.effect as SackOpen).overProduct, isTrue);
      expect(over.state.open, 'top');
      expect(
        transition(const ShopState(), const SackOpened()).effect,
        isA<Unchanged>(),
        reason: 'not before the shop has opened',
      );
    });

    test('the page under it waits: no closing, bagging or opening', () {
      final page = transition(shop, const ProductOpened('top')).state;
      final over = transition(page, const SackOpened()).state;
      expect(transition(over, const ProductClosed()).effect, isA<Unchanged>());
      expect(transition(over, const AddedToBag()).effect, isA<Unchanged>());
      final front = transition(shop, const SackOpened()).state;
      expect(
        transition(front, const ProductOpened('top')).effect,
        isA<Unchanged>(),
      );
      final shut = transition(over, const SackClosed());
      expect(shut.effect, isA<SackClose>());
      expect(shut.state.sack, isFalse);
      expect(shut.state.open, 'top');
      expect(
        transition(shut.state, const SackClosed()).effect,
        isA<Unchanged>(),
      );
    });

    test('a stepper recounts its line, up to the most', () {
      final open = transition(filled(), const SackOpened()).state;
      final digger = open.cart.lines.first;
      final three = transition(open, QuantityChosen(digger.key, 3));
      final recounted = three.effect as Recounted;
      expect(recounted.quantity, 3);
      expect(recounted.count, 4);
      expect(
        recounted.subtotal,
        toyById('digger').priceFor(1) * 3 + toyById('robot').priceFor(0),
      );
      final most = transition(three.state, QuantityChosen(digger.key, 12));
      expect((most.effect as Recounted).quantity, maxQuantity);
      expect(
        transition(most.state, QuantityChosen(digger.key, 10)).effect,
        isA<Unchanged>(),
      );
      expect(
        transition(filled(), QuantityChosen(digger.key, 3)).effect,
        isA<Unchanged>(),
        reason: 'only on the sack page',
      );
      expect(
        transition(open, const QuantityChosen('kite/0/0', 2)).effect,
        isA<Unchanged>(),
      );
    });

    test('a line taken out says where it stood, down to an empty sack', () {
      final open = transition(filled(), const SackOpened()).state;
      final [digger, robot] = open.cart.lines;
      final out = transition(open, LineRemoved(digger.key));
      final unbagged = out.effect as Unbagged;
      expect(unbagged.index, 0);
      expect(unbagged.count, 1);
      expect(unbagged.subtotal, toyById('robot').priceFor(0));
      final zero = transition(out.state, QuantityChosen(robot.key, 0));
      expect((zero.effect as Unbagged).index, 0);
      expect((zero.effect as Unbagged).count, 0);
      expect(zero.state.cart.isEmpty, isTrue);
      expect(
        transition(zero.state, LineRemoved(robot.key)).effect,
        isA<Unchanged>(),
      );
    });

    test('Undo puts the line taken out last back where it stood, once', () {
      final open = transition(filled(), const SackOpened()).state;
      expect(
        transition(open, const LineRestored()).effect,
        isA<Unchanged>(),
        reason: 'nothing was taken out',
      );
      final digger = open.cart.lines.first;
      final out = transition(open, LineRemoved(digger.key)).state;
      final back = transition(out, const LineRestored());
      expect(back.state.cart, open.cart);
      expect((back.effect as Rebagged).key, digger.key);
      expect((back.effect as Rebagged).index, 0);
      expect((back.effect as Rebagged).count, open.cart.count);
      expect(
        transition(back.state, const LineRestored()).effect,
        isA<Unchanged>(),
      );
      // Closing the sack leaves it out for good.
      final shut = transition(out, const SackClosed()).state;
      final again = transition(shut, const SackOpened()).state;
      expect(transition(again, const LineRestored()).effect, isA<Unchanged>());
    });
  });

  group('the checkout', () {
    final today = DateTime(2026, 12, 16);

    // The sack's page open with a digger in it.
    ShopState sack() {
      var state = transition(
        const ShopState(started: true),
        const ProductOpened('digger'),
      ).state;
      state = transition(state, const AddedToBag()).state;
      state = transition(state, const ProductClosed()).state;
      return transition(state, const SackOpened()).state;
    }

    ShopState fill(ShopState state, Map<Field, String> values) {
      for (final MapEntry(:key, :value) in values.entries) {
        state = transition(state, FieldChanged(key, value)).state;
      }
      return state;
    }

    const address = {
      Field.name: 'Ada',
      Field.address: '1 Snow Lane',
      Field.town: 'Frost',
      Field.postcode: 'AB1 2CD',
    };
    const card = {
      Field.cardNumber: '4242 4242 4242 4242',
      Field.cardName: 'Ada',
      Field.expiry: '12/28',
      Field.cvv: '123',
    };

    test('opens over the sack, not on an empty sack nor twice', () {
      final open = transition(sack(), CheckoutOpened(today));
      expect(open.state.checkout?.step, CheckoutStep.delivery);
      expect(
        (open.effect as CheckoutOpen).total,
        open.state.cart.subtotal + Delivery.sleigh.price,
      );
      expect(
        transition(open.state, CheckoutOpened(today)).effect,
        isA<Unchanged>(),
      );
      final empty = transition(
        const ShopState(started: true),
        const SackOpened(),
      ).state;
      expect(transition(empty, CheckoutOpened(today)).effect, isA<Unchanged>());
      expect(
        transition(open.state, const SackClosed()).effect,
        isA<Unchanged>(),
        reason: 'the checkout over it closes first',
      );
      final line = open.state.cart.lines.first.key;
      expect(
        transition(open.state, QuantityChosen(line, 3)).effect,
        isA<Unchanged>(),
      );
    });

    test('a step with problems stops Next, shaking its fields; each goes as it is fixed', () {
      final open = transition(sack(), CheckoutOpened(today)).state;
      final stuck = transition(open, const StepChosen(CheckoutStep.payment));
      final shaken = stuck.effect as Shaken;
      expect(shaken.step, CheckoutStep.delivery);
      expect(shaken.fields, [
        Field.name,
        Field.address,
        Field.town,
        Field.postcode,
      ]);
      expect(stuck.state.checkout?.step, CheckoutStep.delivery);
      final named = transition(
        stuck.state,
        const FieldChanged(Field.name, 'Ada'),
      );
      expect(named.state.checkout?.problems.keys, isNot(contains(Field.name)));
      expect(named.state.checkout?.problems, hasLength(3));
      // A field with no problem shown is not checked while it is typed.
      final typing = transition(open, const FieldChanged(Field.postcode, '1'));
      expect(typing.state.checkout?.problems, isEmpty);
      final filled = fill(open, address);
      final next = transition(filled, const StepChosen(CheckoutStep.payment));
      expect((next.effect as StepTo).step, CheckoutStep.payment);
      // Straight to the review stops at the payment.
      final skip = transition(filled, const StepChosen(CheckoutStep.review));
      expect((skip.effect as Shaken).step, CheckoutStep.payment);
    });

    test('back goes a step back, then to the sack, keeping the form', () {
      var state = fill(
        transition(sack(), CheckoutOpened(today)).state,
        address,
      );
      state = transition(state, const StepChosen(CheckoutStep.payment)).state;
      final back = transition(state, const CheckoutBack());
      expect((back.effect as StepTo).step, CheckoutStep.delivery);
      final shut = transition(back.state, const CheckoutBack());
      expect(shut.effect, isA<CheckoutClose>());
      expect(shut.state.checkout, isNull);
      expect(shut.state.sack, isTrue);
      final again = transition(shut.state, CheckoutOpened(today)).state;
      expect(again.checkout?.form[Field.town], 'Frost');
      expect(again.checkout?.step, CheckoutStep.delivery);
    });

    test('the delivery and gift wrap change the total; the note only with the wrap', () {
      final open = transition(sack(), CheckoutOpened(today)).state;
      final reindeer = transition(
        open,
        const DeliveryChosen(Delivery.reindeer),
      );
      expect((reindeer.effect as Retotalled).total, open.cart.subtotal);
      final wrapped = transition(reindeer.state, const GiftWrapChosen(true));
      expect(
        (wrapped.effect as Retotalled).total,
        open.cart.subtotal + giftWrapPrice,
      );
      expect(
        transition(wrapped.state, const GiftWrapChosen(true)).effect,
        isA<Unchanged>(),
      );
      final long = fill(wrapped.state, {
        ...address,
        Field.giftNote: 'x' * (giftNoteLength + 5),
      });
      final stuck = transition(long, const StepChosen(CheckoutStep.payment));
      expect((stuck.effect as Shaken).fields, [Field.giftNote]);
      final unwrapped = transition(stuck.state, const GiftWrapChosen(false));
      expect(unwrapped.state.checkout?.problems, isEmpty);
      expect(
        transition(
          unwrapped.state,
          const StepChosen(CheckoutStep.payment),
        ).effect,
        isA<StepTo>(),
      );
    });

    test('placing checks every step, then goes through; back to the shop empties the sack', () {
      var state = transition(sack(), CheckoutOpened(today)).state;
      state = fill(state, {...address, ...card});
      state = transition(state, const StepChosen(CheckoutStep.review)).state;
      expect(state.checkout?.step, CheckoutStep.review);
      // A card number spoilt on the way: placing goes back to the payment.
      final spoilt = transition(
        transition(state, const CheckoutBack()).state,
        const FieldChanged(Field.cardNumber, '4242'),
      ).state;
      final forward = transition(spoilt, const StepChosen(CheckoutStep.review));
      expect((forward.effect as Shaken).fields, [Field.cardNumber]);

      final placing = transition(state, const OrderPlaced());
      expect(placing.effect, isA<Placing>());
      expect(placing.state.checkout?.placing, isTrue);
      for (final event in [
        const CheckoutBack(),
        const FieldChanged(Field.name, 'Grace'),
        const OrderPlaced(),
      ]) {
        expect(transition(placing.state, event).effect, isA<Unchanged>());
      }
      final placed = transition(placing.state, const OrderConfirmed());
      final effect = placed.effect as Placed;
      expect(effect.number, orderNumberOf(state.cart, state.checkout!.form));
      expect(effect.count, 1);
      expect(placed.state.checkout?.order, effect.number);
      expect(
        transition(placed.state, const CheckoutBack()).effect,
        isA<Unchanged>(),
      );

      final home = transition(placed.state, const OrderFinished());
      expect(home.effect, isA<OrderClose>());
      expect(home.state.cart.isEmpty, isTrue);
      expect(home.state.sack, isFalse);
      expect(home.state.checkout, isNull);
      expect(home.state.form[Field.town], 'Frost', reason: 'the address stays');
      expect(
        home.state.form[Field.cardNumber],
        '',
        reason: 'the card does not',
      );
    });

    test('paid with QRIS: no card is asked for; the code shows, goes on cancel, and once paid '
        'the order goes through', () {
      var state = transition(sack(), CheckoutOpened(today)).state;
      state = fill(state, address);
      state = transition(state, const StepChosen(CheckoutStep.payment)).state;
      // With no card filled in, the payment step stops the card…
      final stuck = transition(state, const StepChosen(CheckoutStep.review));
      expect(stuck.effect, isA<Shaken>());
      // …but not QRIS, which takes the card's problems away with it.
      final chosen = transition(stuck.state, const PayByChosen(PayBy.qris));
      expect((chosen.effect as PayChosen).payBy, PayBy.qris);
      expect(chosen.state.checkout?.problems, isEmpty);
      expect(
        transition(chosen.state, const PayByChosen(PayBy.qris)).effect,
        isA<Unchanged>(),
      );
      state = transition(
        chosen.state,
        const StepChosen(CheckoutStep.review),
      ).state;
      expect(state.checkout?.step, CheckoutStep.review);

      final shown = transition(state, const OrderPlaced());
      expect(shown.effect, isA<QrisShown>());
      expect(shown.state.checkout?.scanning, isTrue);
      expect(shown.state.checkout?.placing, isFalse);
      for (final event in [
        const FieldChanged(Field.name, 'Grace'),
        const OrderPlaced(),
        const OrderConfirmed(),
        const PayByChosen(PayBy.card),
      ]) {
        expect(transition(shown.state, event).effect, isA<Unchanged>());
      }
      // Back takes the code away, unpaid, as Cancel does; the review shows again.
      for (final event in [const CheckoutBack(), const QrisCancelled()]) {
        final gone = transition(shown.state, event);
        expect(gone.effect, isA<QrisGone>());
        expect(gone.state.checkout?.scanning, isFalse);
        expect(gone.state.checkout?.step, CheckoutStep.review);
        expect(
          transition(gone.state, const QrisPaid()).effect,
          isA<Unchanged>(),
        );
      }

      final paid = transition(shown.state, const QrisPaid());
      expect(paid.effect, isA<QrisPaidShown>());
      expect(paid.state.checkout?.scanning, isFalse);
      expect(paid.state.checkout?.placing, isTrue);
      final placed = transition(paid.state, const OrderConfirmed());
      expect(placed.effect, isA<Placed>());
      final home = transition(placed.state, const OrderFinished());
      expect(home.state.form.payBy, PayBy.qris, reason: 'how to pay stays');
    });
  });

  group('QRIS', () {
    test('the checksum is CRC-16/CCITT-FALSE', () {
      expect(crc16('123456789'), 0x29B1);
      expect(crc16(''), 0xFFFF);
    });

    test("an order's code holds the shop, the amount in rupiah and the bill, and sums right", () {
      final text = qrisPayload(total: 1210000, bill: 'TB-2HAADN');
      expect(text, startsWith('000201010212'));
      expect(text, contains('ID.CO.QRIS.WWW'));
      expect(text, contains('0215$qrisMerchantId'));
      expect(text, contains('5204594553033605407121000058'));
      expect(text, contains('5907TOY BOX6007JAKARTA'));
      expect(text, contains('62130109TB-2HAADN'));
      final body = text.substring(0, text.length - 4);
      expect(body, endsWith('6304'));
      expect(
        text.substring(text.length - 4),
        crc16(body).toRadixString(16).toUpperCase().padLeft(4, '0'),
      );
    });
  });
}
