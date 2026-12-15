import 'package:gerak/moves.dart';
import 'package:test/test.dart';

const five = [0, 1, 2, 3, 4];

void main() {
  group('E30: stagger', () {
    test(
      'computes offsets from start (default), end, center and numeric index',
      () {
        expect(
          five.map((i) => stagger(i, 5, each: 50)).toList(),
          equals([0, 50, 100, 150, 200]),
        );
        expect(
          five
              .map((i) => stagger(i, 5, each: 50, from: StaggerFrom.start))
              .toList(),
          equals([0, 50, 100, 150, 200]),
        );
        expect(
          five
              .map((i) => stagger(i, 5, each: 50, from: StaggerFrom.end))
              .toList(),
          equals([200, 150, 100, 50, 0]),
        );
        expect(
          five
              .map((i) => stagger(i, 5, each: 50, from: StaggerFrom.center))
              .toList(),
          equals([100, 50, 0, 50, 100]),
        );
        expect(
          five
              .map(
                (i) =>
                    stagger(i, 5, each: 50, from: const StaggerFrom.index(1)),
              )
              .toList(),
          equals([50, 0, 50, 100, 150]),
        );
      },
    );

    test(
      'puts both middle items at 0 for an even center and steps by whole items',
      () {
        expect(
          [0, 1, 2, 3]
              .map((i) => stagger(i, 4, each: 40, from: StaggerFrom.center))
              .toList(),
          equals([40, 0, 0, 40]),
        );
        expect(
          [0, 1, 2, 3, 4, 5]
              .map((i) => stagger(i, 6, each: 30, from: StaggerFrom.center))
              .toList(),
          equals([60, 30, 0, 0, 30, 60]),
        );
        expect(stagger(0, 1, each: 40, from: StaggerFrom.center), equals(0));
        expect(
          [0, 1]
              .map((i) => stagger(i, 2, each: 40, from: StaggerFrom.center))
              .toList(),
          equals([0, 0]),
        );
      },
    );

    test('allows each = 0 and fractional numeric from', () {
      expect(stagger(2, 5, each: 0, from: StaggerFrom.end), equals(0));
      expect(
        stagger(0, 4, each: 20, from: const StaggerFrom.index(1.5)),
        equals(30),
      );
    });

    test('throws RangeError on invalid count, i, each, or from', () {
      expect(() => stagger(0, 0, each: 10), throwsRangeError);
      expect(() => stagger(0, -1, each: 10), throwsRangeError);
      // `count: 2.5`, `count: NaN` and `i: 1.5` are skipped: `i` and `count` are ints in Dart.
      expect(() => stagger(-1, 3, each: 10), throwsRangeError);
      expect(() => stagger(3, 3, each: 10), throwsRangeError);
      expect(() => stagger(0, 3, each: -1), throwsRangeError);
      expect(() => stagger(0, 3, each: double.infinity), throwsRangeError);
      expect(() => stagger(0, 3, each: double.nan), throwsRangeError);
      expect(
        () =>
            stagger(0, 3, each: 10, from: const StaggerFrom.index(double.nan)),
        throwsRangeError,
      );
      expect(
        () => stagger(
          0,
          3,
          each: 10,
          from: const StaggerFrom.index(double.infinity),
        ),
        throwsRangeError,
      );
    });
  });
}
