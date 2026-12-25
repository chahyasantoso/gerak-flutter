import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/widgets.dart' show Directionality, SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

final class Coin {
  final int kind;
  Coin(this.kind);
}

const _side = 200;

/// Two sprites of 16 by 24: each half one colour and half another, so a turn shows.
Image _sheet() {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  void half(double x, double y, int colour) => canvas.drawRect(
    Rect.fromLTWH(x, y, 16, 12),
    Paint()..color = Color(colour),
  );
  half(0, 0, 0xFFFF0000);
  half(0, 12, 0xFF00FF00);
  half(16, 0, 0xFF0000FF);
  half(16, 12, 0xFFFFFF00);
  return recorder.endRecording().toImageSync(32, 24);
}

Rect _spriteOf(Coin coin, Pose _) => Rect.fromLTWH(16.0 * coin.kind, 0, 16, 24);

Future<Uint8List> _pixels(CanvasWriter<Coin> writer) async {
  final recorder = PictureRecorder();
  writer.paint(Canvas(recorder));
  final image = await recorder.endRecording().toImage(_side, _side);
  final bytes = await image.toByteData();
  image.dispose();
  return bytes!.buffer.asUint8List();
}

/// The share of pixels that differ clearly between [a] and [b]: edges may be smoothed another way.
double _different(Uint8List a, Uint8List b) {
  var count = 0;
  for (var i = 0; i < a.length; i += 4) {
    for (var c = 0; c < 4; c += 1) {
      if ((a[i + c] - b[i + c]).abs() > 24) {
        count += 1;
        break;
      }
    }
  }
  return count / (_side * _side);
}

/// Counts the calls a writer makes to draw.
final class _CountingCanvas extends Fake implements Canvas {
  final List<int> batches = [];
  final List<bool> faded = [];
  int singles = 0;

  @override
  void drawRawAtlas(
    Image atlas,
    Float32List rstTransforms,
    Float32List rects,
    Int32List? colors,
    BlendMode? blendMode,
    Rect? cullRect,
    Paint paint,
  ) {
    batches.add(rects.length ~/ 4);
    faded.add(colors != null);
  }

  @override
  void drawImageRect(Image image, Rect src, Rect dst, Paint paint) =>
      singles += 1;

  @override
  void save() {}
  @override
  void restore() {}
  @override
  void translate(double dx, double dy) {}
  @override
  void rotate(double radians) {}
  @override
  void scale(double sx, [double? sy]) {}
}

void main() {
  group('SpriteWriter', () {
    late Image sheet;
    setUp(() => sheet = _sheet());
    tearDown(() => sheet.dispose());

    /// Fails when the batch looks other than the same nodes drawn one by one.
    Future<void> expectSame(List<Pose> poses) async {
      final batch = SpriteWriter<Coin>(image: sheet, sprite: _spriteOf);
      final single = CanvasWriter<Coin>(
        draw: (canvas, coin, pose) => canvas.drawImageRect(
          sheet,
          _spriteOf(coin, pose),
          Rect.fromCenter(center: Offset.zero, width: 16, height: 24),
          Paint()..filterQuality = FilterQuality.low,
        ),
      );
      for (final (i, pose) in poses.indexed) {
        final coin = Coin(i % 2);
        batch.write(coin, pose);
        single.write(coin, pose);
      }
      final drawn = await _pixels(single);
      expect(drawn.any((byte) => byte != 0), isTrue);
      expect(_different(await _pixels(batch), drawn), lessThan(0.004));
    }

    test('draws what a canvas writer draws', () async {
      await expectSame(const [
        {'x': 40, 'y': 40},
        {'x': 100, 'y': 40, 'rotate': 90},
        {'x': 150, 'y': 40, 'scale': 2, 'rotate': 180},
        {'x': 40, 'y': 100, 'opacity': 0.5},
        {'x': 100, 'y': 100, 'rotate': 30, 'scale': 1.5, 'opacity': 0.7},
        {'x': 150, 'y': 110, 'scaleX': 2, 'scaleY': 0.5},
        {'x': 60, 'y': 160, 'scaleX': -1, 'opacity': 0.4},
        {'x': 104, 'y': 104, 'z': -1},
        {'x': 150, 'y': 160, 'opacity': 0},
      ]);
    });

    test('draws a crowd at random poses as a canvas writer does', () async {
      final random = math.Random(3);
      // On whole pixels, so the two smooth no edge their own way.
      await expectSame([
        for (var i = 0; i < 60; i += 1)
          {
            'x': 20.0 + random.nextInt(160),
            'y': 20.0 + random.nextInt(160),
            'z': random.nextInt(3).toDouble(),
            'rotate': 90.0 * random.nextInt(4),
            'scale': 1.0 + random.nextInt(2),
            'opacity': 0.25 * (1 + random.nextInt(4)),
          },
      ]);
    });

    test('hands the nodes over together, split only by a stretch', () {
      final writer = SpriteWriter<Coin>(image: sheet, sprite: _spriteOf);
      for (var i = 0; i < 100; i += 1) {
        writer.write(Coin(0), {'x': i.toDouble()});
      }
      final together = _CountingCanvas();
      writer.paint(together);
      expect(together.batches, [100]);
      expect(together.faded, [false]);

      writer
        ..write(Coin(1), const {'z': 1, 'scaleX': 2})
        ..write(Coin(1), const {'z': 2, 'opacity': 0.5})
        ..write(Coin(1), const {'z': 2, 'opacity': 0});
      final split = _CountingCanvas();
      writer.paint(split);
      expect(split.batches, [100, 1]);
      expect(split.faded, [false, true]);
      expect(split.singles, 1);
    });

    test('draws an image made for a dense screen at its own size', () async {
      final writer = SpriteWriter<Coin>(
        image: sheet,
        sprite: _spriteOf,
        imageScale: 2,
      )..write(Coin(0), const {'x': 50, 'y': 50});
      final pixels = await _pixels(writer);
      int alpha(int x, int y) => pixels[(y * _side + x) * 4 + 3];
      expect(alpha(50, 50), 255);
      expect(alpha(47, 45), 255);
      expect(alpha(57, 50), 0);
      expect(alpha(50, 60), 0);
    });

    testWidgets('is shown by a GerakCanvas and moved by an engine', (
      tester,
    ) async {
      final clock = ManualClock();
      final writer = SpriteWriter<Coin>(image: sheet, sprite: _spriteOf);
      final engine = createEngine<Coin>(clock: clock, writer: writer);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(child: GerakCanvas(writer: writer)),
        ),
      );
      final coin = Coin(0);
      engine.element(coin, const {'x': 5});
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(writer.painted, [coin]);
    });
  });
}
