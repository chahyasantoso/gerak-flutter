import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shop/src/ui/look.dart' show serif;
import 'package:shop/src/ui/text_picture.dart';

void main() {
  const text = 'Dig-It Digger';
  const style = TextStyle(
    fontFamily: serif,
    fontSize: 24,
    fontWeight: FontWeight.w600,
    height: 1.15,
    color: Color(0xFF000000),
  );
  final screen = GlobalKey();

  setUpAll(() async {
    final font = FontLoader(serif)
      ..addFont(rootBundle.load('assets/fonts/Fraunces-600-normal.ttf'));
    await font.load();
  });

  Future<void> show(
    WidgetTester tester,
    Widget line, {
    required Size box,
    MediaQueryData media = const MediaQueryData(devicePixelRatio: 3),
  }) => tester.pumpWidget(
    MediaQuery(
      data: media,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RepaintBoundary(
            key: screen,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: SizedBox.fromSize(size: box, child: line),
            ),
          ),
        ),
      ),
    ),
  );

  Future<Uint8List> pixels(WidgetTester tester) async {
    final render =
        screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await render.toImage(pixelRatio: 3);
      final data = await image.toByteData();
      image.dispose();
      return data!.buffer.asUint8List();
    });
    return bytes!;
  }

  /// The mean difference between two pictures' bytes, from 0 (the same) to 255.
  double difference(Uint8List a, Uint8List b) {
    expect(a.length, b.length);
    var sum = 0;
    for (var i = 0; i < a.length; i++) {
      sum += (a[i] - b[i]).abs();
    }
    return sum / a.length;
  }

  ui.Image pictureIn(WidgetTester tester) =>
      tester.widget<RawImage>(find.byType(RawImage)).image!;

  testWidgets('looks as the text it stands for, small and large', (
    tester,
  ) async {
    for (final box in const [
      Size(120, 24),
      Size(170, 28),
      Size(200, 34),
      Size(260, 34),
    ]) {
      const line = FittedBox(
        alignment: Alignment.centerLeft,
        child: Text(text, maxLines: 1, style: style),
      );
      await show(tester, line, box: box);
      final live = await pixels(tester);
      await show(
        tester,
        Transform.translate(offset: const Offset(1, 0), child: line),
        box: box,
      );
      final moved = await pixels(tester);
      await show(
        tester,
        const TextPicture(
          text,
          style: style,
          alignment: Alignment.centerLeft,
          oversample: 1.2,
        ),
        box: box,
      );
      final picture = await pixels(tester);
      // The letters' edges come out a little different on each system, so the measure is the same
      // text one pixel off its place.
      final onePixel = difference(live, moved);
      expect(onePixel, greaterThan(5), reason: 'the text shows in $box');
      expect(
        difference(live, picture),
        lessThan(onePixel / 2),
        reason: 'the picture lies on the text in $box',
      );
    }
  });

  testWidgets('keeps its picture as the box changes size', (tester) async {
    const line = TextPicture(text, style: style);
    await show(tester, line, box: const Size(170, 28));
    final first = pictureIn(tester);
    await show(tester, line, box: const Size(200, 34));
    expect(pictureIn(tester), same(first));
  });

  testWidgets('draws anew for another text, colour or text size', (
    tester,
  ) async {
    const box = Size(170, 28);
    await show(tester, const TextPicture(text, style: style), box: box);
    var last = pictureIn(tester);

    Future<void> expectNew(Widget line, {MediaQueryData? media}) async {
      await show(
        tester,
        line,
        box: box,
        media: media ?? const MediaQueryData(devicePixelRatio: 3),
      );
      expect(pictureIn(tester), isNot(same(last)));
      expect(last.debugDisposed, isTrue, reason: 'the old picture is freed');
      last = pictureIn(tester);
    }

    await expectNew(const TextPicture('Whirl Top', style: style));
    final day = style.copyWith(color: const Color(0xFF884400));
    await expectNew(TextPicture('Whirl Top', style: day));
    final width = last.width;
    await expectNew(
      TextPicture('Whirl Top', style: day),
      media: const MediaQueryData(
        devicePixelRatio: 3,
        textScaler: TextScaler.linear(1.5),
      ),
    );
    expect(last.width, closeTo(width * 1.5, 3));
    await show(tester, const SizedBox(), box: box);
    expect(last.debugDisposed, isTrue, reason: 'and the last one at the end');
  });
}
