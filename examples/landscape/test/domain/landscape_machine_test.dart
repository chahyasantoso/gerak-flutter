import 'package:flutter_test/flutter_test.dart';
import 'package:landscape/src/domain/landscape_effect.dart';
import 'package:landscape/src/domain/landscape_event.dart';
import 'package:landscape/src/domain/landscape_machine.dart';
import 'package:landscape/src/domain/landscape_state.dart';
import 'package:landscape/src/domain/stage_size.dart';

void main() {
  const idle = LandscapeState();

  test('a move shifts the layers by where the pointer is', () {
    final (next, effects) = transition(idle, const PointerMoved(1280, 0));
    expect(next, idle);
    expect(effects, [const Parallax(1, -1)]);
  });

  test('a press on the sky sends a gust and counts it', () {
    final (next, effects) = transition(idle, const PointerPressed(600, 200));
    expect(effects, [const Gust()]);
    expect(next.gusts, 1);
    expect(next.drawing, isFalse);
  });

  test('a press on the pond starts drawing and drops a ring', () {
    final (next, effects) = transition(
      idle,
      const PointerPressed(400, lakeTop + 100),
    );
    expect(next.drawing, isTrue);
    expect(next.rings, 1);
    expect(effects.single, isA<Ring>());
    final ring = effects.single as Ring;
    expect((ring.x, ring.y), (400, 100));
    // Nearer the viewer, larger.
    expect(ring.size, greaterThan(0.55));
    expect(ring.size, lessThan(1.35));
  });

  test('no ring starts in the strip by the shore', () {
    final (next, effects) = transition(
      idle,
      const PointerPressed(400, lakeTop + ringMargin - 1),
    );
    expect(next.drawing, isTrue);
    expect(effects, isEmpty);
  });

  test('a drag leaves rings spaced apart, then stops on release', () {
    var (state, _) = transition(idle, const PointerPressed(400, lakeTop + 60));
    var (next, effects) = transition(
      state,
      const PointerMoved(410, lakeTop + 60),
    );
    expect(effects.whereType<Ring>(), isEmpty, reason: 'too close');
    (next, effects) = transition(next, const PointerMoved(430, lakeTop + 60));
    expect(effects.whereType<Ring>(), hasLength(1));
    expect(effects.whereType<Parallax>(), hasLength(1));
    (state, effects) = transition(next, const PointerReleased());
    expect(state.drawing, isFalse);
    (next, effects) = transition(state, const PointerMoved(500, lakeTop + 60));
    expect(effects.whereType<Ring>(), isEmpty);
  });

  test('reduced motion ignores every event', () {
    const calm = LandscapeState(reduced: true);
    for (final event in const [
      PointerMoved(10, 10),
      PointerPressed(10, 10),
      PointerPressed(10, lakeTop + 100),
      PointerReleased(),
    ]) {
      final (next, effects) = transition(calm, event);
      expect(next, calm);
      expect(effects, isEmpty);
    }
  });
}
