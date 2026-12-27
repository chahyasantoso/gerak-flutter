import 'package:flutter_test/flutter_test.dart';
import 'package:shop/src/motion/page_turn.dart';

void main() {
  const count = 12;
  List<double> letters(double away) => [
    for (var i = 0; i < count; i++) letterBoldness(i, count, away),
  ];

  test('a headline is all bold in the middle and all light a page away', () {
    expect(letters(0), everyElement(1));
    expect(letters(1), everyElement(0));
    expect(letters(-1), everyElement(0));
    expect(letters(-3), everyElement(0));
  });

  test('coming in from the right, the first letter turns bold first', () {
    final half = letters(-0.45);
    expect(half.first, 1);
    expect(half.last, lessThan(0.2));
    for (var i = 1; i < count; i++) {
      expect(half[i], lessThanOrEqualTo(half[i - 1]));
    }
  });

  test('leaving to the left, the first letter turns light first', () {
    final half = letters(0.45);
    expect(half.first, lessThan(0.2));
    expect(half.last, 1);
  });

  test('a letter only grows bolder as its page comes nearer', () {
    for (var i = 0; i < count; i++) {
      var last = 0.0;
      for (var away = -1.0; away <= 0; away += 0.01) {
        final now = letterBoldness(i, count, away);
        expect(now, greaterThanOrEqualTo(last));
        last = now;
      }
    }
  });

  test('a name of one letter changes too', () {
    expect(letterBoldness(0, 1, 0), 1);
    expect(letterBoldness(0, 1, -1), 0);
  });
}
