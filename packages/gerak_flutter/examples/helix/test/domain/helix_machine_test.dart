import 'package:flutter_test/flutter_test.dart';
import 'package:helix/src/domain/helix_effect.dart';
import 'package:helix/src/domain/helix_event.dart';
import 'package:helix/src/domain/helix_machine.dart';
import 'package:helix/src/domain/helix_state.dart';

void main() {
  const start = Browsing(10, target: 3);

  group('browsing', () {
    test('a drag follows the finger, held a little past the ends', () {
      final step = transition(start, const DragBy(0.6));
      expect((step.state as Browsing).target, closeTo(3.6, 1e-9));
      final spin = step.effect as SpinTo;
      expect(spin.target, closeTo(3.6, 1e-9));
      expect(spin.follow, isTrue);

      final pulled = transition(const Browsing(10), const DragBy(-5));
      expect((pulled.state as Browsing).target, -overscroll);
      final pushed = transition(const Browsing(10, target: 9), const DragBy(5));
      expect((pushed.state as Browsing).target, 9 + overscroll);
    });

    test('a release coasts with its speed and lands on a card', () {
      final step = transition(
        const Browsing(10, target: 3.2),
        const Release(10), // 10 items/s coasts 3 items
      );
      expect((step.state as Browsing).target, 6);
      final spin = step.effect as SpinTo;
      expect(spin.target, 6);
      expect(spin.follow, isFalse);
    });

    test('a hard fling stops at the last card', () {
      final step = transition(start, const Release(100));
      expect((step.state as Browsing).target, 9);
    });

    test('a slow release from overscroll springs back to the end', () {
      final step = transition(
        const Browsing(10, target: -0.4),
        const Release(0),
      );
      expect((step.state as Browsing).target, 0);
    });

    test('a tap brings that card to the front', () {
      final step = transition(start, const Focus(7));
      expect((step.state as Browsing).target, 7);
      expect((step.effect as Picked).index, 7);
      expect((step.state as Browsing).focused, 7);
    });

    test('ignores a tap on a card outside the list', () {
      final step = transition(start, const Focus(10));
      expect(step.state, same(start));
      expect(step.effect, isA<Unchanged>());
    });

    test('steps from the nearest card, within the list', () {
      final next = transition(const Browsing(10, target: 3.4), const StepBy(1));
      expect((next.state as Browsing).target, 4);
      final first = transition(const Browsing(10), const StepBy(-1));
      expect(first.effect, isA<Unchanged>());
    });

    test('a release already on a card changes nothing', () {
      final step = transition(start, const Release(0));
      expect(step.state, same(start));
      expect(step.effect, isA<Unchanged>());
    });
  });

  group('touring', () {
    test('starts from the nearest card and resumes there', () {
      final tour = transition(
        const Browsing(10, target: 4.3),
        const ToggleTour(),
      );
      expect(tour.state, isA<Touring>());
      expect((tour.effect as TourStarted).from, 4);

      final back = transition(tour.state, const ToggleTour());
      expect((back.state as Browsing).target, 4);
      expect((back.effect as TourEnded).resume, 4);
    });

    test('ignores drags, taps and steps', () {
      const touring = Touring(10, resume: 2);
      for (final event in const [DragBy(1), Release(5), Focus(3), StepBy(1)]) {
        final step = transition(touring, event);
        expect(step.state, same(touring));
        expect(step.effect, isA<Unchanged>());
      }
    });
  });
}
