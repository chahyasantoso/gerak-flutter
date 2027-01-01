import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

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

  group('what paints behind a repaint boundary inside the child', () {
    Widget page(SnapshotImage image, {Widget? also, required Listenable on}) =>
        Directionality(
          textDirection: TextDirection.ltr,
          child: Overlay(
            initialEntries: [
              OverlayEntry(
                builder: (_) => Center(
                  child: Column(
                    children: [
                      Snapshot(
                        image: image,
                        child: Column(
                          children: [
                            RepaintBoundary(
                              child: CustomPaint(
                                size: const Size(40, 20),
                                painter: _Painter(on),
                              ),
                            ),
                            ?also,
                          ],
                        ),
                      ),
                      ListenableBuilder(
                        listenable: image,
                        builder: (_, _) => RawImage(image: image.image),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );

    for (final (name, also) in [
      ('is taken again', null),
      // It is put in its place in every frame, so it can't tell of a change.
      (
        'takes no picture after picture with a follower in it',
        CompositedTransformFollower(
          link: LayerLink(),
          child: const SizedBox(width: 5, height: 5),
        ),
      ),
    ]) {
      testWidgets(name, (tester) async {
        final image = SnapshotImage();
        final tick = ValueNotifier(0);
        addTearDown(image.dispose);
        addTearDown(tick.dispose);
        var pictures = 0;
        image.addListener(() => pictures += 1);

        await tester.pumpWidget(page(image, on: tick, also: also));
        await tester.pumpAndSettle();
        expect(pictures, 1);
        tick.value += 1;
        await tester.pumpAndSettle();
        expect(pictures, also == null ? 2 : 1);
      });
    }
  });

  testWidgets('another image or sharpness gets a picture too', (tester) async {
    final first = SnapshotImage();
    final second = SnapshotImage();
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    const child = SizedBox(width: 10, height: 10);
    Widget page(SnapshotImage image, double oversample) => Center(
      child: Snapshot(image: image, oversample: oversample, child: child),
    );
    await tester.pumpWidget(page(first, 1));
    expect(first.image, isNotNull);
    await tester.pumpWidget(page(second, 1));
    expect(second.image, isNotNull);
    expect(first.box, isNull);
    await tester.pumpWidget(page(second, 2));
    expect(second.ratio, 2 * first.ratio);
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

final class _Painter extends CustomPainter {
  const _Painter(Listenable on) : super(repaint: on);

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Offset.zero & size, Paint());

  @override
  bool shouldRepaint(_Painter old) => false;
}
