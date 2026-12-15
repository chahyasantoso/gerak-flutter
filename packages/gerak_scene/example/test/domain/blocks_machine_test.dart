import 'package:blocks/src/domain/blocks_effect.dart';
import 'package:blocks/src/domain/blocks_event.dart';
import 'package:blocks/src/domain/blocks_machine.dart';
import 'package:blocks/src/domain/blocks_state.dart';
import 'package:blocks/src/domain/layout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const loading = Loading(6);
  const ring = Showing(6, layout: Layout.ring);

  test('loading ends with the blocks falling into the ring', () {
    final step = transition(loading, const Loaded());
    expect(
      step.state,
      isA<Showing>().having((s) => s.layout, 'layout', Layout.ring),
    );
    expect(
      step.effect,
      isA<Enter>().having((e) => e.layout, 'layout', Layout.ring),
    );
  });

  test('nothing happens while loading but the load', () {
    for (final event in [
      const Arrange(Layout.tower),
      const PickNext(),
      const Drop(),
    ]) {
      final step = transition(loading, event);
      expect(identical(step.state, loading), isTrue);
      expect(step.effect, isA<Unchanged>());
    }
  });

  test(
    'arranging changes layout and keeps the pick; the same layout does nothing',
    () {
      const picked = Showing(6, layout: Layout.ring, picked: 3);
      final step = transition(picked, const Arrange(Layout.wave));
      expect((step.state as Showing).layout, Layout.wave);
      expect((step.state as Showing).picked, 3);
      expect(
        step.effect,
        isA<Rearrange>().having((e) => e.picked, 'picked', 3),
      );
      expect(
        transition(ring, const Arrange(Layout.ring)).effect,
        isA<Unchanged>(),
      );
    },
  );

  test('lift next goes round the blocks and drops the one before', () {
    var state = ring as BlocksState;
    final lifted = <int?>[];
    final dropped = <int?>[];
    for (var i = 0; i < 7; i++) {
      final step = transition(state, const PickNext());
      state = step.state;
      final effect = step.effect as Pick;
      lifted.add(effect.picked);
      dropped.add(effect.dropped);
    }
    expect(lifted, [0, 1, 2, 3, 4, 5, 0]);
    expect(dropped, [null, 0, 1, 2, 3, 4, 5]);
  });

  test('drop lowers the picked block, and does nothing with none picked', () {
    final step = transition(
      const Showing(6, layout: Layout.tower, picked: 2),
      const Drop(),
    );
    expect((step.state as Showing).picked, isNull);
    expect(
      step.effect,
      isA<Pick>()
          .having((e) => e.dropped, 'dropped', 2)
          .having((e) => e.picked, 'picked', null),
    );
    expect(transition(ring, const Drop()).effect, isA<Unchanged>());
  });
}
