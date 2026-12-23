import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:shop/src/ui/picture_fade.dart';

/// Paints a square in [colour] and counts how often it is asked to.
class _Square extends CustomPainter {
  final Color colour;
  final List<int> painted;

  const _Square(this.colour, this.painted);

  @override
  void paint(Canvas canvas, Size size) {
    painted[0]++;
    canvas.drawRect(Offset.zero & size, Paint()..color = colour);
  }

  @override
  bool shouldRepaint(_Square old) => old.colour != colour;
}

void main() {
  const red = Color(0xFFFF0000);
  const blue = Color(0xFF0000FF);
  final node = GerakNode(name: 'faded');
  final writer = WidgetWriter();
  final screen = GlobalKey();
  late List<int> painted;

  Future<void> show(WidgetTester tester, Color colour) => tester.pumpWidget(
    RepaintBoundary(
      key: screen,
      child: ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: Center(
          child: PictureFade(
            node: node,
            bleed: 10,
            child: CustomPaint(
              size: const Size.square(100),
              painter: _Square(colour, painted),
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> fadeTo(WidgetTester tester, double opacity) async {
    writer.write(node, {'opacity': opacity});
    await tester.pump();
  }

  /// The colour in the middle of the screen, and just outside the square.
  Future<(Color, Color)> seen(WidgetTester tester) async {
    final render =
        screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final (width, bytes) = (await tester.runAsync(() async {
      final image = await render.toImage();
      final bytes = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      final width = image.width;
      image.dispose();
      return (width, bytes!);
    }))!;
    Color at(int x, int y) {
      final i = (y * width + x) * 4;
      return Color.fromARGB(
        bytes.getUint8(i + 3),
        bytes.getUint8(i),
        bytes.getUint8(i + 1),
        bytes.getUint8(i + 2),
      );
    }

    return (at(400, 300), at(400, 245));
  }

  RenderPictureFade fade(WidgetTester tester) =>
      tester.renderObject(find.byType(PictureFade));

  setUp(() {
    painted = [0];
    writer.write(node, {'opacity': 1.0});
  });

  testWidgets('paints its child once for a whole fade', (tester) async {
    await show(tester, red);
    expect(painted[0], 1);
    expect(fade(tester).showsPicture, isFalse);

    await fadeTo(tester, 0.9);
    expect(fade(tester).showsPicture, isTrue);
    expect(painted[0], 2);
    for (final opacity in [0.8, 0.6, 0.5]) {
      await fadeTo(tester, opacity);
    }
    expect(painted[0], 2);
    final (middle, outside) = await seen(tester);
    expect(middle.g, closeTo(0.5, 0.02));
    expect(middle.r, closeTo(1, 0.02));
    expect(outside, const Color(0xFFFFFFFF));

    await fadeTo(tester, 0);
    expect(fade(tester).showsPicture, isFalse);
    expect((await seen(tester)).$1, const Color(0xFFFFFFFF));
    await fadeTo(tester, 1);
    expect(fade(tester).showsPicture, isFalse);
    expect((await seen(tester)).$1, red);
  });

  testWidgets('a part set apart lets what is under it show through', (
    tester,
  ) async {
    final screenOf = RepaintBoundary(
      key: screen,
      child: ColoredBox(
        color: const Color(0xFFFFFFFF),
        child: Center(
          child: PictureFade(
            node: node,
            bleed: 10,
            child: CustomPaint(
              size: const Size.square(100),
              painter: _Square(red, painted),
              child: FadesApart(
                child: CustomPaint(
                  size: const Size.square(100),
                  painter: _Square(blue, [0]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(screenOf);
    expect((await seen(tester)).$1, blue);

    // Half white and half red, then half of that and half blue.
    await fadeTo(tester, 0.5);
    expect(fade(tester).showsPicture, isTrue);
    final (middle, _) = await seen(tester);
    expect(middle.r, closeTo(0.5, 0.02));
    expect(middle.g, closeTo(0.25, 0.02));
    expect(middle.b, closeTo(0.75, 0.02));
  });

  testWidgets('shows a change made part way through a fade', (tester) async {
    await show(tester, red);
    await fadeTo(tester, 0.5);
    expect(fade(tester).showsPicture, isTrue);

    // The frame it changes in shows it, and the next one takes its picture again.
    await show(tester, blue);
    expect(fade(tester).showsPicture, isFalse);
    var (middle, _) = await seen(tester);
    expect(middle.b, closeTo(1, 0.02));
    expect(middle.r, closeTo(0.5, 0.02));
    await fadeTo(tester, 0.4);
    expect(fade(tester).showsPicture, isTrue);
    (middle, _) = await seen(tester);
    expect(middle.r, closeTo(0.6, 0.02));
  });
}
