import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

void main() {
  group('swipedAside', () {
    test(
      'goes past the distance or faster than the fling, the ways it may go',
      () {
        expect(swipedAside(-120, 0, distance: 96), isTrue);
        expect(swipedAside(120, 0, distance: 96), isTrue);
        expect(swipedAside(-40, 0, distance: 96), isFalse);
        expect(swipedAside(-40, -1200, distance: 96, fling: 900), isTrue);
        expect(swipedAside(-40, -600, distance: 96, fling: 900), isFalse);
        expect(swipedAside(120, 0, distance: 96, right: false), isFalse);
        expect(
          swipedAside(-40, 1200, distance: 96, fling: 900, right: false),
          isFalse,
        );
      },
    );
  });

  testWidgets(
    'SwipeAside reports the drag steps and the speed it lets go at, over what it lies on',
    (tester) async {
      var starts = 0;
      var moved = 0.0;
      double? letGo;
      var taps = 0;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 300,
              height: 60,
              child: SwipeAside(
                under: const Text('Later'),
                onStart: () => starts += 1,
                onMove: (by) => moved += by,
                onLetGo: (speed) => letGo = speed,
                child: GestureDetector(
                  onTap: () => taps += 1,
                  child: const Text('Row'),
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Later'), findsOneWidget);
      await tester.fling(find.text('Row'), const Offset(-150, 0), 1000);
      expect(starts, 1);
      expect(moved, lessThan(-100));
      expect(letGo, lessThan(0));
      await tester.tap(find.text('Row'));
      expect(taps, 1);
    },
  );

  testWidgets('SwipeAside without onMove cannot be swiped', (tester) async {
    var letGo = false;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SwipeAside(
          onLetGo: (_) => letGo = true,
          child: const SizedBox(width: 300, height: 60, child: Text('Row')),
        ),
      ),
    );
    await tester.fling(find.text('Row'), const Offset(-150, 0), 1000);
    expect(letGo, isFalse);
  });
}
