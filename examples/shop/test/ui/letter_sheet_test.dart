import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:shop/src/domain/catalogue.dart';
import 'package:shop/src/ui/letter_sheet.dart';
import 'package:shop/src/ui/type.dart';

/// How much ink each pixel of [draw]'s picture has.
Future<Uint8List> _ink(void Function(Canvas canvas) draw) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder)..scale(2));
  final picture = recorder.endRecording();
  final image = await picture.toImage(640, 100);
  final bytes = (await image.toByteData())!.buffer.asUint8List();
  picture.dispose();
  image.dispose();
  return Uint8List.fromList([
    for (var i = 3; i < bytes.length; i += 4) bytes[i],
  ]);
}

int _sum(Uint8List ink) => ink.fold(0, (sum, value) => sum + value);

void main() {
  const black = Color(0xFF000000);
  late LetterSheet sheet;

  Future<void> load(WidgetTester tester) async {
    await loadSdkFonts(tester);
    sheet = LetterSheet.of(
      [for (final toy in catalogue) toy.name],
      style: cardNameStyle(black),
      scaler: TextScaler.noScaling,
      pixelRatio: 2,
    );
    addTearDown(sheet.dispose);
  }

  Future<Uint8List> drawn(String name, double boldness) => _ink(
    (canvas) => sheet.paint(
      canvas,
      const Offset(8, 8),
      name,
      colour: black,
      boldness: (_, _) => boldness,
    ),
  );

  testWidgets('a name all bold matches its plain text, so the two can swap', (
    tester,
  ) async {
    await load(tester);
    await tester.runAsync(() async {
      for (final toy in catalogue) {
        final line = TextPainter(
          text: TextSpan(text: toy.name, style: cardNameStyle(black)),
          textDirection: TextDirection.ltr,
        )..layout();
        final plain = await _ink(
          (canvas) => line.paint(canvas, const Offset(8, 8)),
        );
        line.dispose();
        final sheeted = await drawn(toy.name, 1);
        var apart = 0;
        for (var i = 0; i < plain.length; i++) {
          apart += (plain[i] - sheeted[i]).abs();
        }
        // The edges differ by how they fall between the pixels, and nothing else does.
        expect(apart / _sum(plain), lessThan(0.15), reason: toy.name);
      }
    });
  });

  testWidgets('a light name has much less ink than a bold one', (tester) async {
    await load(tester);
    await tester.runAsync(() async {
      for (final toy in catalogue) {
        final light = _sum(await drawn(toy.name, 0));
        final half = _sum(await drawn(toy.name, 0.5));
        final bold = _sum(await drawn(toy.name, 1));
        expect(light, lessThan(half), reason: toy.name);
        expect(light / bold, lessThan(0.6), reason: toy.name);
      }
    });
  });

  testWidgets('letters that would end past the room are left out', (
    tester,
  ) async {
    await load(tester);
    await tester.runAsync(() async {
      final name = catalogue.first.name;
      final cut = await _ink(
        (canvas) => sheet.paint(
          canvas,
          const Offset(8, 8),
          name,
          colour: black,
          boldness: (_, _) => 1,
          maxWidth: 60,
        ),
      );
      for (var i = 0; i < cut.length; i++) {
        if (i % 640 > (8 + 60 + 4) * 2) expect(cut[i], 0);
      }
      expect(_sum(cut), greaterThan(0));
    });
  });
}
