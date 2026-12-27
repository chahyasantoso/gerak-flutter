import 'package:flutter_test/flutter_test.dart';
import 'package:shop/src/motion/page_turn.dart';

void main() {
  const count = 12;

  test('a headline is all black in the middle and all gray a page away', () {
    expect(inkedLetters(count, 0), (from: 0, to: count));
    for (final away in [-3.0, -1.0, 1.0, 3.0]) {
      final (:from, :to) = inkedLetters(count, away);
      expect(to - from, 0, reason: 'at $away');
    }
  });

  test('coming in from the right, the first letter turns black first', () {
    expect(inkedLetters(count, -0.45), (from: 0, to: 6));
  });

  test('leaving to the left, the first letter turns gray first', () {
    expect(inkedLetters(count, 0.45), (from: 6, to: count));
  });

  test('the letters change one at a time through a slow swipe', () {
    var last = 0;
    for (var step = 0; step <= 1000; step++) {
      final (:from, :to) = inkedLetters(count, -1 + step / 1000);
      expect(from, 0);
      expect(to - last, anyOf(0, 1), reason: 'step $step');
      last = to;
    }
    expect(last, count);
  });
}
