import 'package:flutter_test/flutter_test.dart';
import 'package:shop/src/domain/cart.dart';
import 'package:shop/src/domain/catalogue.dart';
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

    test('prices read as dollars and cents', () {
      expect(formatPrice(3400), '\$34.00');
      expect(formatPrice(1205), '\$12.05');
      expect(formatPrice(0), '\$0.00');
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
  });
}
