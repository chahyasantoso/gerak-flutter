// Tests for Shared: numbers with a place in every state and nothing to show.
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/theater.dart';

sealed class _Drawer {
  const _Drawer();
}

final class _Closed extends _Drawer {
  const _Closed();
}

final class _Open extends _Drawer {
  const _Open();
}

void main() {
  test(
    'Shared starts at initial state, moves on show, and disposes cleanly',
    () {
      final clock = ManualClock();
      final engine = createEngine<Object?>(
        clock: clock,
        writer: WidgetWriter(),
      );
      addTearDown(engine.dispose);

      final shared = Shared<_Drawer>(
        engine,
        'drawer',
        state: const _Closed(),
        at: (s) => switch (s) {
          _Closed() => const {'open': 0},
          _Open() => const {'open': 1},
        },
        go: (_, _) => const Glide(200),
      );

      expect(shared.node.name, 'drawer');
      expect(shared.read('open'), 0);

      shared.show(const _Open());
      clock.step(100);
      expect(shared.read('open'), greaterThan(0.1));
      expect(shared.read('open'), lessThan(0.9));

      clock.step(200);
      expect(shared.read('open'), closeTo(1, 0.01));

      shared.dispose();
      clock.step(16);
      expect(engine.inspectAll(), isEmpty);
    },
  );

  test('Shared supports timed numbers', () {
    final clock = ManualClock();
    final engine = createEngine<Object?>(clock: clock, writer: WidgetWriter());
    addTearDown(engine.dispose);

    final shared = Shared<_Drawer>(
      engine,
      'timer',
      state: const _Open(),
      at: (_) => const {'progress': 0},
      timed: (s, now) => switch (s) {
        _Closed() => null,
        _Open() => {'progress': (now / 1000).clamp(0, 1).toDouble()},
      },
    );
    addTearDown(shared.dispose);

    clock.step(500);
    expect(shared.read('progress'), closeTo(0.5, 0.02));
  });
}
