// Draws the phone's launch screen pictures and the app's icons, from the same gift sack the shop
// draws, into the Android and iOS projects. Run it after changing the sack or its size:
//   flutter test tool/launch_art_test.dart
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shop/src/ui/launch.dart';
import 'package:shop/src/ui/look.dart';
import 'package:shop/src/ui/parts/sack_button.dart' show SackPainter;

/// Android's densities: each folder's name and its px per dp.
const _densities = {
  'mdpi': 1.0,
  'hdpi': 1.5,
  'xhdpi': 2.0,
  'xxhdpi': 3.0,
  'xxxhdpi': 4.0,
};

const _android = 'android/app/src/main/res';
const _ios = 'ios/Runner/Assets.xcassets';

/// The sack in a square [box], drawn full.
void _sack(Canvas canvas, Rect box) {
  canvas
    ..save()
    ..translate(box.left, box.top);
  const SackPainter().paint(canvas, box.size);
  canvas.restore();
}

/// The icon's night behind the sack: the night sky, a drift of snow along the bottom and snow
/// falling, on a square of [side] px.
void _night(Canvas canvas, double side) {
  final look = ShopLook.starryNight;
  final square = Rect.fromLTWH(0, 0, side, side);
  canvas
    ..drawRect(
      square,
      Paint()
        ..shader = ui.Gradient.linear(square.topCenter, square.bottomCenter, [
          look.skyTop,
          look.skyBottom,
        ]),
    )
    ..drawOval(
      Rect.fromCenter(
        center: Offset(side * 0.5, side * 1.02),
        width: side * 1.5,
        height: side * 0.42,
      ),
      Paint()..color = const Color(0xFFEAF1FA),
    );
  // The same flakes every time.
  final random = math.Random(7);
  final snow = Paint()..color = const Color(0xCCFFFFFF);
  for (var i = 0; i < 26; i++) {
    final at = Offset(
      random.nextDouble() * side,
      random.nextDouble() * side * 0.78,
    );
    // None over the sack.
    if ((at - Offset(side / 2, side * 0.5)).distance < side * 0.33) continue;
    canvas.drawCircle(at, side * (0.008 + random.nextDouble() * 0.014), snow);
  }
}

/// A [side] px icon: the night, and the sack standing in the snow.
void _icon(Canvas canvas, double side) {
  _night(canvas, side);
  final sack = side * 0.56;
  _sack(
    canvas,
    Rect.fromLTWH((side - sack) / 2, side * 0.83 - sack, sack, sack),
  );
}

Future<void> _png(
  String path,
  int px,
  void Function(Canvas canvas, double side) draw,
) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder), px.toDouble());
  final image = await recorder.endRecording().toImage(px, px);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(data!.buffer.asUint8List());
}

void main() {
  testWidgets('draws the launch screens and the icons', (tester) async {
    await tester.runAsync(() async {
      for (final MapEntry(key: name, value: scale) in _densities.entries) {
        // The launch screen before Android 12: the sack alone, as big as the loading page draws it.
        await _png(
          '$_android/drawable-$name/launch_sack.png',
          (launchSackSize * scale).round(),
          (canvas, side) => _sack(canvas, Rect.fromLTWH(0, 0, side, side)),
        );
        // Android 12 and on: the same sack in the middle of the splash's 288 dp icon.
        await _png(
          '$_android/drawable-$name/splash_sack.png',
          (288 * scale).round(),
          (canvas, side) {
            final sack = side * launchSackSize / 288;
            _sack(
              canvas,
              Rect.fromCenter(
                center: Offset(side / 2, side / 2),
                width: sack,
                height: sack,
              ),
            );
          },
        );
        // The icon for launchers without adaptive icons: rounded, on its own.
        await _png(
          '$_android/mipmap-$name/ic_launcher.png',
          (48 * scale).round(),
          (canvas, side) {
            canvas.clipRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(0, 0, side, side),
                Radius.circular(side * 0.22),
              ),
            );
            _icon(canvas, side);
          },
        );
        // The adaptive icon's two layers, 108 dp each: the night, and the sack in its safe middle.
        await _png(
          '$_android/mipmap-$name/ic_launcher_background.png',
          (108 * scale).round(),
          _night,
        );
        await _png(
          '$_android/mipmap-$name/ic_launcher_foreground.png',
          (108 * scale).round(),
          (canvas, side) {
            final sack = side * 0.5;
            _sack(
              canvas,
              Rect.fromLTWH((side - sack) / 2, side * 0.78 - sack, sack, sack),
            );
          },
        );
      }
      // iOS: the launch screen's sack at 1x, 2x and 3x, and every icon its set names.
      for (final (suffix, scale) in [('', 1), ('@2x', 2), ('@3x', 3)]) {
        await _png(
          '$_ios/LaunchImage.imageset/LaunchImage$suffix.png',
          (launchSackSize * scale).round(),
          (canvas, side) => _sack(canvas, Rect.fromLTWH(0, 0, side, side)),
        );
      }
      final icons = File('$_ios/AppIcon.appiconset/Contents.json')
          .readAsStringSync();
      final names = RegExp(
        r'"filename"\s*:\s*"(Icon-App-([\d.]+)x[\d.]+@(\d)x\.png)"',
      );
      for (final match in names.allMatches(icons)) {
        final px = (double.parse(match[2]!) * int.parse(match[3]!)).round();
        await _png('$_ios/AppIcon.appiconset/${match[1]}', px, _icon);
      }
    });
  });
}
