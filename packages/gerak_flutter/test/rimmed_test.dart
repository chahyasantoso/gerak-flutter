import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/src/curved/snapshot.dart'
    show debugOnSnapshotTaken;

const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);
const _dark = Color(0xFF111111);

Paint _fill(Color color) => Paint()..color = color;

/// A picture of [size] dots each way, thrown away after the test.
Future<ui.Image> _picture(
  WidgetTester tester,
  int size,
  void Function(Canvas) draw,
) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder));
  final drawn = recorder.endRecording();
  final image = await tester.runAsync(() => drawn.toImage(size, size));
  drawn.dispose();
  addTearDown(image!.dispose);
  return image;
}

Widget _page(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(child: child),
);

typedef _Dot = ({int r, int g, int b, int a});

/// What a widget looks like in a square of [side], read in logical pixels.
class _Shot {
  final ByteData bytes;
  final int width;
  final double ratio;
  const _Shot(this.bytes, this.width, this.ratio);

  _Dot at(double x, double y) {
    final i = ((y * ratio).round() * width + (x * ratio).round()) * 4;
    return (
      r: bytes.getUint8(i),
      g: bytes.getUint8(i + 1),
      b: bytes.getUint8(i + 2),
      a: bytes.getUint8(i + 3),
    );
  }

  static Future<_Shot> of(
    WidgetTester tester,
    Widget child, {
    required double side,
    double ratio = 1,
  }) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      _page(
        RepaintBoundary(
          key: key,
          child: SizedBox.square(
            dimension: side,
            child: Center(child: child),
          ),
        ),
      ),
    );
    final box =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final shot = await tester.runAsync(() async {
      final image = await box.toImage(pixelRatio: ratio);
      final bytes = await image.toByteData();
      image.dispose();
      return _Shot(bytes!, image.width, ratio);
    });
    return shot!;
  }
}

void main() {
  for (final ratio in [1.0, 3.0]) {
    testWidgets('a rim on every side, the picture as it was (x$ratio)', (
      tester,
    ) async {
      const color = Color(0xFF2288CC);
      final image = await _picture(
        tester,
        (60 * ratio).round(),
        (canvas) => canvas
          ..scale(ratio)
          ..drawRect(const Rect.fromLTWH(15, 15, 30, 30), _fill(color)),
      );
      // The square is at 25 to 55 on a page of 80, so its rim goes from 21 to 59.
      final shot = await _Shot.of(
        tester,
        Rimmed(image: image, pixelRatio: ratio, shadow: null),
        side: 80,
        ratio: ratio,
      );

      final middle = shot.at(40, 40);
      expect(middle.r, closeTo(0x22, 2));
      expect(middle.g, closeTo(0x88, 2));
      expect(middle.b, closeTo(0xCC, 2));
      for (final (x, y) in [(23, 40), (57, 40), (40, 23), (40, 57), (23, 23)]) {
        final rim = shot.at(x + 0.0, y + 0.0);
        expect(rim.a, greaterThan(200));
        expect(rim.r, greaterThan(200));
      }
      for (final (x, y) in [(18, 40), (62, 40), (40, 18), (40, 62)]) {
        expect(shot.at(x + 0.0, y + 0.0).a, lessThan(5));
      }
    });
  }

  testWidgets('the rim round a point is round', (tester) async {
    final image = await _picture(
      tester,
      41,
      (canvas) => canvas.drawCircle(const Offset(20.5, 20.5), 2, _fill(_dark)),
    );
    final shot = await _Shot.of(
      tester,
      Rimmed(image: image, pixelRatio: 1, rim: 8, color: _red, shadow: null),
      side: 41,
    );
    for (var degrees = 0; degrees < 360; degrees += 5) {
      final way = Offset.fromDirection(degrees * math.pi / 180);
      final inside = way * 8.5, outside = way * 12;
      expect(
        shot.at(20 + inside.dx, 20 + inside.dy).a,
        greaterThan(128),
        reason: 'at $degrees degrees',
      );
      expect(shot.at(20 + outside.dx, 20 + outside.dy).a, lessThan(5));
    }
  });

  testWidgets('no gaps beside a thin line or in a hole, half see-through', (
    tester,
  ) async {
    final image = await _picture(
      tester,
      60,
      (canvas) => canvas
        ..drawRect(const Rect.fromLTWH(12, 15, 2, 30), _fill(_dark))
        ..drawRect(
          const Rect.fromLTWH(33, 21, 18, 18),
          _fill(_dark)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6,
        ),
    );
    final shot = await _Shot.of(
      tester,
      Rimmed(
        image: image,
        pixelRatio: 1,
        rim: 6,
        color: _red.withValues(alpha: 0.5),
        shadow: null,
      ),
      side: 60,
    );
    // Near the line, at the edge of its rim, and 2 inside the hole.
    for (final x in [16.0, 18.0, 38.0]) {
      final rim = shot.at(x, 30);
      expect(rim.a, closeTo(128, 12), reason: 'at $x');
      expect(rim.r, greaterThan(110), reason: 'at $x');
    }
  });

  testWidgets('without a rim, nothing of its colour shows', (tester) async {
    final image = await _picture(
      tester,
      40,
      (canvas) => canvas.drawCircle(const Offset(20, 20), 12.5, _fill(_dark)),
    );
    final shot = await _Shot.of(
      tester,
      Rimmed(image: image, pixelRatio: 1, rim: 0, color: _red, shadow: null),
      side: 40,
    );
    for (var x = 0.0; x < 40; x += 1) {
      expect(shot.at(x, 12).r, lessThan(0x20), reason: 'at $x');
    }
  });

  testWidgets('the shadow fades evenly, and lies where it was put', (
    tester,
  ) async {
    final image = await _picture(
      tester,
      60,
      (canvas) => canvas.drawPaint(_fill(_dark)),
    );
    final shot = await _Shot.of(
      tester,
      Rimmed(
        image: image,
        pixelRatio: 1,
        rim: 0,
        shadow: const Shadow(
          color: Color(0xFF000000),
          offset: Offset(40, 0),
          blurRadius: 16,
        ),
      ),
      side: 200,
    );
    // The picture is at 70 to 130, so the right edge of its shadow is at 170.
    double shade(int x) {
      var sum = 0;
      for (var y = 90; y < 110; y += 1) {
        sum += shot.at(x + 0.0, y + 0.0).a;
      }
      return sum / 20 / 255;
    }

    expect(shade(150), closeTo(1, 0.02));
    expect(shade(170), closeTo(0.5, 0.1));
    expect(shade(190), lessThan(0.02));
    for (var x = 150; x < 190; x += 1) {
      final step = shade(x) - shade(x + 1);
      expect(step, inInclusiveRange(-0.03, 0.08), reason: 'at $x');
    }
  });

  testWidgets('several at once each keep their own rim', (tester) async {
    final image = await _picture(
      tester,
      30,
      (canvas) =>
          canvas.drawRect(const Rect.fromLTWH(8, 8, 14, 14), _fill(_dark)),
    );
    final shot = await _Shot.of(
      tester,
      Row(
        children: [
          for (final (rim, color) in [(3.0, _red), (6.0, _blue)])
            Rimmed(
              image: image,
              pixelRatio: 1,
              rim: rim,
              color: color,
              shadow: null,
            ),
        ],
      ),
      side: 60,
    );
    final left = shot.at(6, 30), right = shot.at(34, 30);
    expect(left.r - left.b, greaterThan(250));
    expect(right.b - right.r, greaterThan(250));
    expect(shot.at(3, 30).a, 0, reason: 'the first rim is 3 wide, not 6');
  });

  testWidgets('is drawn once while it moves, and again when it changes', (
    tester,
  ) async {
    final image = await _picture(
      tester,
      40,
      (canvas) => canvas.drawCircle(const Offset(20, 20), 12, _fill(_red)),
    );
    var drawn = 0;
    debugOnSnapshotTaken = (_, _) => drawn += 1;
    addTearDown(() => debugOnSnapshotTaken = null);
    final node = GerakNode(rest: const {'x': 0, 'y': 0});
    addTearDown(node.dispose);
    Widget sticker({double rim = 4}) => _page(
      Moved(
        node: node,
        child: Rimmed(image: image, pixelRatio: 1, rim: rim),
      ),
    );
    await tester.pumpWidget(sticker());
    expect(tester.getSize(find.byType(Rimmed)), const Size(40, 40));
    expect(drawn, 1);

    final writer = WidgetWriter();
    for (var i = 1; i <= 10; i += 1) {
      writer.write(node, {'x': i * 5.0, 'y': i * 2.0});
      await tester.pump();
    }
    await tester.pumpWidget(sticker());
    expect(drawn, 1);

    await tester.pumpWidget(sticker(rim: 6));
    expect(drawn, 2);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(image.debugDisposed, isFalse);
  });
}
