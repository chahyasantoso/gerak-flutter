import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:helix/src/ui/curved/snapshot.dart';

void main() {
  testWidgets('takes a picture of its child, again only when it repaints', (
    tester,
  ) async {
    final image = SnapshotImage();
    addTearDown(image.dispose);
    final colour = ValueNotifier(const Color(0xFF3366FF));
    var pictures = 0;
    image.addListener(() => pictures++);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: Snapshot(
            image: image,
            child: SizedBox(
              width: 100,
              height: 60,
              child: ValueListenableBuilder(
                valueListenable: colour,
                builder: (_, c, _) => ColoredBox(color: c),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(image.image, isNotNull);
    expect(image.image!.width, (100 * image.ratio).round());
    expect(image.box!.size, const Size(100, 60));
    final first = pictures;
    expect(first, greaterThan(0));

    // Nothing changed: no new picture.
    await tester.pump();
    await tester.pump();
    expect(pictures, first);

    colour.value = const Color(0xFFFF6633);
    await tester.pump();
    await tester.pump();
    expect(pictures, greaterThan(first));
  });

  testWidgets('the hidden child takes no taps of its own', (tester) async {
    final image = SnapshotImage();
    addTearDown(image.dispose);
    var taps = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: Snapshot(
            image: image,
            child: GestureDetector(
              onTap: () => taps++,
              child: const SizedBox(width: 100, height: 60),
            ),
          ),
        ),
      ),
    );
    await tester.tapAt(tester.getCenter(find.byType(Snapshot)));
    expect(taps, 0);
  });
}
