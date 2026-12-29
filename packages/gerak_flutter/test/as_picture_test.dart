import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/src/as_picture.dart' show RenderAsPicture;
import 'package:gerak_flutter/testing.dart';

const _white = Color(0xFFFFFFFF);
const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);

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
  final screen = GlobalKey();

  Widget onWhite(Widget child, {double ratio = 1}) => MediaQuery(
    data: MediaQueryData(devicePixelRatio: ratio),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: screen,
        child: ColoredBox(
          color: _white,
          child: Center(child: child),
        ),
      ),
    ),
  );

  Future<ByteData> pixels(WidgetTester tester, {double ratio = 1}) async {
    final render =
        screen.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await render.toImage(pixelRatio: ratio);
      final bytes = await image.toByteData(
        format: ui.ImageByteFormat.rawStraightRgba,
      );
      image.dispose();
      return bytes!;
    });
    return bytes!;
  }

  /// The colour at [x], [y] of the 800 by 600 screen.
  Future<Color> seenAt(WidgetTester tester, int x, int y) async {
    final bytes = await pixels(tester);
    final i = (y * 800 + x) * 4;
    return Color.fromARGB(
      bytes.getUint8(i + 3),
      bytes.getUint8(i),
      bytes.getUint8(i + 1),
      bytes.getUint8(i + 2),
    );
  }

  Future<Color> middle(WidgetTester tester) => seenAt(tester, 400, 300);

  RenderAsPicture render(WidgetTester tester) =>
      tester.renderObject(find.byType(AsPicture));

  group('with a node', () {
    final node = GerakNode(name: 'faded');
    final writer = WidgetWriter();
    late List<int> painted;

    Widget square(Color colour, {Widget? child}) => CustomPaint(
      size: const Size.square(100),
      painter: _Square(colour, painted),
      child: child,
    );

    Future<void> show(WidgetTester tester, Widget child) => tester.pumpWidget(
      onWhite(AsPicture(node: node, bleed: 10, child: child)),
    );

    Future<void> fadeTo(WidgetTester tester, double opacity) async {
      writer.write(node, {'opacity': opacity});
      await tester.pump();
    }

    setUp(() {
      painted = [0];
      writer.write(node, {'opacity': 1.0});
    });

    testWidgets('paints its child once for a whole fade', (tester) async {
      await show(tester, square(_red));
      expect(painted[0], 1);
      expect(render(tester).showsPicture, isFalse);

      await fadeTo(tester, 0.9);
      expect(render(tester).showsPicture, isTrue);
      expect(painted[0], 2);
      for (final opacity in [0.8, 0.6, 0.5]) {
        await fadeTo(tester, opacity);
      }
      expect(painted[0], 2);
      final faded = await middle(tester);
      expect(faded.g, closeTo(0.5, 0.02));
      expect(faded.r, closeTo(1, 0.02));
      expect(await seenAt(tester, 400, 245), _white);

      await fadeTo(tester, 0);
      expect(render(tester).showsPicture, isFalse);
      expect(await middle(tester), _white);
      await fadeTo(tester, 1);
      expect(render(tester).showsPicture, isFalse);
      expect(await middle(tester), _red);
    });

    testWidgets('a part set apart lets what is under it show through', (
      tester,
    ) async {
      await show(
        tester,
        square(
          _red,
          child: FadesApart(
            child: CustomPaint(
              size: const Size.square(100),
              painter: _Square(_blue, [0]),
            ),
          ),
        ),
      );
      expect(await middle(tester), _blue);

      // Half white and half red, then half of that and half blue.
      await fadeTo(tester, 0.5);
      expect(render(tester).showsPicture, isTrue);
      final seen = await middle(tester);
      expect(seen.r, closeTo(0.5, 0.02));
      expect(seen.g, closeTo(0.25, 0.02));
      expect(seen.b, closeTo(0.75, 0.02));
    });

    testWidgets('shows a change made part way through a fade', (tester) async {
      await show(tester, square(_red));
      await fadeTo(tester, 0.5);
      expect(render(tester).showsPicture, isTrue);

      // The frame it changes in shows it, and the next one takes its picture again.
      await show(tester, square(_blue));
      expect(render(tester).showsPicture, isFalse);
      var seen = await middle(tester);
      expect(seen.b, closeTo(1, 0.02));
      expect(seen.r, closeTo(0.5, 0.02));
      await fadeTo(tester, 0.4);
      expect(render(tester).showsPicture, isTrue);
      seen = await middle(tester);
      expect(seen.r, closeTo(0.6, 0.02));
    });

    testWidgets(
      'paints its child once while its node scales and returns live at 1',
      (tester) async {
        await show(tester, square(_red));
        expect(painted[0], 1);
        expect(render(tester).showsPicture, isFalse);

        for (final scale in [1.05, 1.15, 1.08, 0.8]) {
          writer.write(node, {'scale': scale, 'opacity': 1.0});
          await tester.pump();
          expect(render(tester).showsPicture, isTrue, reason: 'scale $scale');
        }
        expect(painted[0], 2);

        writer.write(node, {'scale': 1.0, 'opacity': 1.0});
        await tester.pump();
        expect(render(tester).showsPicture, isFalse);
        expect(await middle(tester), _red);
      },
    );
  });

  group('without a node', () {
    const text = 'Dig-It Digger';
    const style = TextStyle(
      fontFamily: 'Roboto',
      fontSize: 24,
      color: Color(0xFF000000),
    );

    Widget line({
      required Size box,
      Widget Function(Widget text) as = _live,
      String text = text,
      TextStyle style = style,
      double ratio = 3,
    }) => onWhite(
      SizedBox.fromSize(
        size: box,
        child: FittedBox(
          alignment: Alignment.centerLeft,
          child: as(Text(text, maxLines: 1, style: style)),
        ),
      ),
      ratio: ratio,
    );

    /// The mean difference between two pictures' bytes, from 0 (the same) to 255.
    double difference(ByteData a, ByteData b) {
      expect(a.lengthInBytes, b.lengthInBytes);
      var sum = 0.0;
      for (var i = 0; i < a.lengthInBytes; i++) {
        sum += (a.getUint8(i) - b.getUint8(i)).abs();
      }
      return sum / a.lengthInBytes;
    }

    testWidgets('looks as the text it stands for, small and large', (
      tester,
    ) async {
      await loadSdkFonts(tester);
      for (final box in const [
        Size(120, 24),
        Size(170, 28),
        Size(200, 34),
        Size(260, 34),
      ]) {
        await tester.pumpWidget(line(box: box));
        final live = await pixels(tester, ratio: 3);
        await tester.pumpWidget(
          line(
            box: box,
            as: (text) =>
                Transform.translate(offset: const Offset(1, 0), child: text),
          ),
        );
        final moved = await pixels(tester, ratio: 3);
        await tester.pumpWidget(
          line(
            box: box,
            as: (text) => AsPicture(oversample: 1.5, child: text),
          ),
        );
        expect(render(tester).showsPicture, isTrue);
        final picture = await pixels(tester, ratio: 3);
        // Letters' edges come out a little different on each system, so the measure is the same
        // text one pixel off its place.
        final onePixel = difference(live, moved);
        expect(onePixel, greaterThan(0.1), reason: 'the text shows in $box');
        expect(
          difference(live, picture),
          lessThan(onePixel / 2),
          reason: 'the picture lies on the text in $box',
        );
      }
    });

    testWidgets('is taken once, however its size on the screen changes', (
      tester,
    ) async {
      final painted = [0];
      Widget at(double side) => onWhite(
        SizedBox.square(
          dimension: side,
          child: FittedBox(
            child: AsPicture(
              child: CustomPaint(
                size: const Size.square(100),
                painter: _Square(_red, painted),
              ),
            ),
          ),
        ),
      );
      for (final side in [100.0, 140.0, 220.0, 60.0]) {
        await tester.pumpWidget(at(side));
        expect(await middle(tester), _red);
        final edge = 400 + side ~/ 2;
        expect(await seenAt(tester, edge - 3, 300), _red, reason: '$side');
        expect(await seenAt(tester, edge + 3, 300), _white, reason: '$side');
      }
      expect(painted[0], 1);
    });

    testWidgets('shows a change in the frame it is made', (tester) async {
      Widget square(Color colour) => onWhite(
        AsPicture(
          child: CustomPaint(
            size: const Size.square(100),
            painter: _Square(colour, [0]),
          ),
        ),
      );
      await tester.pumpWidget(square(_red));
      expect(await middle(tester), _red);
      await tester.pumpWidget(square(_blue));
      expect(render(tester).showsPicture, isTrue);
      expect(await middle(tester), _blue);
    });

    testWidgets('its child still takes taps', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        onWhite(
          AsPicture(
            child: GestureDetector(
              onTap: () => taps++,
              child: const ColoredBox(
                color: _red,
                child: SizedBox.square(dimension: 100),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(GestureDetector));
      expect(taps, 1);
    });
  });

  testWidgets('goes from a fade to a picture and back as its node changes', (
    tester,
  ) async {
    final node = GerakNode(name: 'at rest');
    Widget square(GerakNode? node) => onWhite(
      AsPicture(
        node: node,
        child: CustomPaint(
          size: const Size.square(100),
          painter: _Square(_red, [0]),
        ),
      ),
    );
    await tester.pumpWidget(square(node));
    expect(render(tester).showsPicture, isFalse);
    await tester.pumpWidget(square(null));
    expect(render(tester).showsPicture, isTrue);
    await tester.pumpWidget(square(node));
    expect(render(tester).showsPicture, isFalse);
    expect(await middle(tester), _red);
  });

  testWidgets('draws a child that cannot be taken live', (tester) async {
    await tester.pumpWidget(
      onWhite(
        AsPicture(
          child: Stack(
            children: [
              CustomPaint(
                size: const Size.square(100),
                painter: _Square(_red, [0]),
              ),
              const _PhoneView(),
            ],
          ),
        ),
      ),
    );
    expect(render(tester).showsPicture, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('checkScene tracks fade opacity through AsPicture', (
    tester,
  ) async {
    final report = await checkScene(
      tester,
      _FadingPictureOverText.new,
      SceneScript.parse('{"steps": [{"wait": 400}]}'),
      size: const Size(240, 120),
    );
    expect(report.errors, isEmpty, reason: '$report');
    expect(report.clean, isTrue, reason: '$report');
  });

  testWidgets('bleedInsets captures directional overflow without vertical pad', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(800, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final node = GerakNode(name: 'shifted');
    final writer = WidgetWriter();
    await tester.pumpWidget(
      onWhite(
        AsPicture(
          node: node,
          bleedInsets: const EdgeInsets.only(right: 24),
          child: SizedBox.square(
            dimension: 60,
            child: OverflowBox(
              alignment: Alignment.centerLeft,
              maxWidth: 80,
              child: const ColoredBox(
                color: _red,
                child: SizedBox(width: 80, height: 60),
              ),
            ),
          ),
        ),
      ),
    );
    writer.write(node, const {'opacity': 0.5});
    await tester.pump();
    expect(render(tester).showsPicture, isTrue);
    // The right overflow (+10 px past the 60 px box) is captured by right: 24.
    expect(await seenAt(tester, 400 + 30 + 10, 300), isNot(_white));
    writer.dispose();
    node.dispose();
  });
}

class _FadingPictureOverText extends StatefulWidget {
  const _FadingPictureOverText();

  @override
  State<_FadingPictureOverText> createState() => _FadingPictureOverTextState();
}

class _FadingPictureOverTextState extends State<_FadingPictureOverText> {
  final GerakStage _stage = GerakStage();
  final GerakNode _cover = GerakNode(name: 'cover');
  final GerakNode _inner = GerakNode(name: 'inner');
  late final GerakElement<Object?> _coverElement = _stage.engine.element(
    _cover,
    const {'opacity': 0},
  );
  late final GerakElement<Object?> _innerElement = _stage.engine.element(
    _inner,
    const {'x': 2},
  );

  @override
  void initState() {
    super.initState();
    _innerElement.run(
      Move<void>((t, _, _, _) {
        if (t >= 50.0) return null;
        return {'x': 2.0 * (t / 50.0).clamp(0.0, 1.0)};
      }, name: 'nudge'),
      null,
    );
    _coverElement.run(
      Move<void>((t, _, _, _) {
        if (t >= 240.0) return null;
        return {'opacity': 1.0 - (t / 240.0).clamp(0.0, 1.0)};
      }, name: 'fade'),
      null,
    );
  }

  @override
  void dispose() {
    _stage.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Text(
            'Underneath',
            style: TextStyle(fontSize: 20, color: _blue),
          ),
          Moved(
            node: _cover,
            selfFade: true,
            child: AsPicture(
              node: _cover,
              child: Moved(
                node: _inner,
                child: const ColoredBox(
                  color: _red,
                  child: SizedBox(width: 140, height: 40),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _live(Widget text) => text;

/// Stands for a view of the phone's own, which no picture can be taken of.
class _PhoneView extends LeafRenderObjectWidget {
  const _PhoneView();

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPhoneView();
}

class _RenderPhoneView extends RenderBox {
  @override
  bool get sizedByParent => true;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(const Size.square(10));

  @override
  void paint(PaintingContext context, Offset offset) =>
      context.addLayer(PlatformViewLayer(rect: offset & size, viewId: 1));
}
