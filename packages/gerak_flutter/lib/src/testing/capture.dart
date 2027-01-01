import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// One captured frame: its image and the label it gets on a sheet.
final class CapturedFrame {
  final ui.Image image;
  final String label;
  const CapturedFrame(this.image, this.label);
}

/// The boundary every capture reads: the scene check and reel render wrap the app in it.
Widget captureBoundary(GlobalKey key, Widget app) =>
    RepaintBoundary(key: key, child: app);

/// The current picture of the app under [key], at its logical size.
Future<ui.Image> captureBoundaryImage(
  WidgetTester tester,
  GlobalKey key,
) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await tester.runAsync(() => boundary.toImage());
  return image!;
}

/// Waits for the images that are still loading, such as an `Image.asset` that was just built, and
/// shows them. They load in real time, which a test's clock leaves out. Gives up after a second.
Future<void> loadImages(WidgetTester tester) async {
  final cache = PaintingBinding.instance.imageCache;
  for (var i = 0; i < 100 && cache.pendingImageCount > 0; i += 1) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

/// The image as PNG bytes.
Future<Uint8List> pngBytes(WidgetTester tester, ui.Image image) async {
  final data = await tester.runAsync(
    () => image.toByteData(format: ui.ImageByteFormat.png),
  );
  return data!.buffer.asUint8List();
}

/// The picture in the PNG [file].
Future<ui.Image> readPng(WidgetTester tester, File file) async {
  final image = await tester.runAsync(() async {
    final codec = await ui.instantiateImageCodec(file.readAsBytesSync());
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  });
  return image!;
}

final _framePattern = RegExp(r'^frame-(\d{5})\.png$');

/// The name a reel's frame has: `frame-00000` and on.
String frameName(int frame) => 'frame-${frame.toString().padLeft(5, '0')}';

/// Where a reel in [folder] has the picture of [frame].
String framePath(Directory folder, int frame) =>
    '${folder.path}/${frameName(frame)}.png';

/// The pictures of a reel's frames in [folder], by their number. Empty where there is no folder.
Map<int, File> frameFiles(Directory folder) => {
  if (folder.existsSync())
    for (final file in folder.listSync().whereType<File>())
      if (_framePattern.firstMatch(file.uri.pathSegments.last)
          case final match?)
        int.parse(match[1]!): file,
};

/// The image's pixels, 4 bytes each: red, green, blue, alpha.
Future<Uint8List> pixelBytes(WidgetTester tester, ui.Image image) async {
  final data = await tester.runAsync(
    () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
  );
  return data!.buffer.asUint8List();
}

/// Where [box] is on the page under [root], as far as it lies within [size].
Rect areaOn(RenderObject root, RenderBox box, Size size) =>
    MatrixUtils.transformRect(
      box.getTransformTo(root),
      Offset.zero & box.size,
    ).intersect(Offset.zero & size);

/// The box round all pixels in which [a] and [b] differ and how many there are, both of pictures
/// [width] wide and as high as each other, or null where they are the same. With [within] only that
/// part is looked at.
///
/// With [loosely] a pixel counts only when it isn't between the colours next to it in the other
/// picture: what was drawn from a picture, or a fraction of a pixel away, is no difference then.
({Rect bounds, int pixels})? differenceBetween(
  Uint8List a,
  Uint8List b,
  int width, {
  Rect? within,
  bool loosely = false,
}) {
  final one = a.buffer.asUint32List(a.offsetInBytes, a.lengthInBytes ~/ 4);
  final other = b.buffer.asUint32List(b.offsetInBytes, b.lengthInBytes ~/ 4);
  final all = Rect.fromLTRB(0, 0, width * 1.0, (one.length ~/ width) * 1.0);
  final area = within == null ? all : all.intersect(within);
  var left = width, right = -1, top = -1, bottom = -1, pixels = 0;
  for (var y = area.top.floor(); y < area.bottom; y += 1) {
    for (var x = area.left.floor(); x < area.right; x += 1) {
      final i = y * width + x;
      if (one[i] == other[i]) continue;
      if (loosely && (_isAmong(a, b, i, width) || _isAmong(b, a, i, width))) {
        continue;
      }
      pixels += 1;
      left = math.min(left, x);
      right = math.max(right, x);
      bottom = y;
      if (top < 0) top = y;
    }
  }
  if (top < 0) return null;
  return (
    bounds: Rect.fromLTRB(
      left.toDouble(),
      top.toDouble(),
      right + 1.0,
      bottom + 1.0,
    ),
    pixels: pixels,
  );
}

/// Whether pixel [i] of [a] is between the darkest and the lightest of the nine round it in [b], in
/// each of its colours, or as good as: see-through layers over each other add up to this much.
bool _isAmong(Uint8List a, Uint8List b, int i, int width) {
  const slack = 16;
  final height = b.length ~/ 4 ~/ width;
  final x = i % width, y = i ~/ width;
  for (var channel = 0; channel < 4; channel += 1) {
    var least = 255, most = 0;
    for (var ny = math.max(0, y - 1); ny <= math.min(height - 1, y + 1); ny++) {
      for (
        var nx = math.max(0, x - 1);
        nx <= math.min(width - 1, x + 1);
        nx++
      ) {
        final value = b[(ny * width + nx) * 4 + channel];
        least = math.min(least, value);
        most = math.max(most, value);
      }
    }
    final value = a[i * 4 + channel];
    if (value < least - slack || value > most + slack) return false;
  }
  return true;
}

/// A 64-bit FNV-1a hash of the image's pixels, to compare two renders of one frame.
Future<String> pixelHash(WidgetTester tester, ui.Image image) async {
  final bytes = await pixelBytes(tester, image);
  var hash = 0xcbf29ce484222325;
  const prime = 0x100000001b3;
  for (final byte in bytes) {
    hash ^= byte;
    hash = (hash * prime) & 0xFFFFFFFFFFFFFFFF;
  }
  return hash.toUnsigned(64).toRadixString(16).padLeft(16, '0');
}

Future<void> writePng(WidgetTester tester, ui.Image image, String path) async {
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(await pngBytes(tester, image));
}

bool _fontsLoaded = false;

/// Loads Roboto and the Material icons from the Flutter SDK, and the fonts the app's own pubspec
/// declares, so the app's text and the sheet's labels draw as letters rather than the test font's
/// boxes. Skips the SDK's fonts when they can't be found, and the app's when it declares none.
Future<void> loadSdkFonts(WidgetTester tester) async {
  if (_fontsLoaded) return;
  await _loadAppFonts(tester);
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) {
    _fontsLoaded = true;
    return;
  }
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<void> load(String family, List<String> files) async {
    final present = files
        .map((f) => File('$dir/$f'))
        .where((f) => f.existsSync())
        .toList();
    if (present.isEmpty) return;
    // Every future of the load is made inside runAsync: one made in the test's fake zone would
    // never complete there.
    await tester.runAsync(() async {
      final loader = FontLoader(family);
      for (final file in present) {
        loader.addFont(
          Future.value(ByteData.sublistView(file.readAsBytesSync())),
        );
      }
      await loader.load();
    });
  }

  await load('Roboto', [
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
  ]);
  await load('MaterialIcons', ['MaterialIcons-Regular.otf']);
  _fontsLoaded = true;
}

/// Loads every font family in the app's font manifest: those its pubspec declares under `fonts`.
/// Material's own icons are loaded from the SDK, so they are left out here.
Future<void> _loadAppFonts(WidgetTester tester) async {
  await tester.runAsync(() async {
    final String manifest;
    try {
      manifest = await rootBundle.loadString('FontManifest.json');
    } on Object {
      return;
    }
    final families = jsonDecode(manifest);
    if (families is! List) return;
    for (final family in families) {
      if (family is! Map) continue;
      final name = family['family'];
      final fonts = family['fonts'];
      if (name is! String || fonts is! List || name == 'MaterialIcons') {
        continue;
      }
      final loader = FontLoader(name);
      for (final font in fonts) {
        final asset = font is Map ? font['asset'] : null;
        if (asset is String) loader.addFont(rootBundle.load(asset));
      }
      await loader.load();
    }
  });
}

/// A contact sheet: [frames] in a grid of up to [columns], each scaled to [cellWidth] with its
/// label under it, written as a PNG to [path].
Future<void> writeSheet(
  WidgetTester tester,
  List<CapturedFrame> frames,
  String path, {
  int columns = 4,
  double cellWidth = 320,
}) async {
  if (frames.isEmpty) return;
  const pad = 12.0;
  const labelHeight = 22.0;
  final first = frames.first.image;
  final scale = cellWidth / first.width;
  final cellHeight = first.height * scale;
  final cols = math.min(columns, frames.length);
  final rows = (frames.length / cols).ceil();
  final width = pad + cols * (cellWidth + pad);
  final height = pad + rows * (cellHeight + labelHeight + pad);

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()..color = const Color(0xFFF2F2F2),
    );
  for (var i = 0; i < frames.length; i += 1) {
    final left = pad + (i % cols) * (cellWidth + pad);
    final top = pad + (i ~/ cols) * (cellHeight + labelHeight + pad);
    final image = frames[i].image;
    final dest = Rect.fromLTWH(
      left,
      top,
      cellWidth,
      image.height * cellWidth / image.width,
    );
    canvas
      ..drawRect(dest.inflate(1), Paint()..color = const Color(0xFFBDBDBD))
      ..drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        dest,
        Paint()..filterQuality = FilterQuality.medium,
      );
    final label = TextPainter(
      text: TextSpan(
        text: frames[i].label,
        style: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 13,
          color: Color(0xFF212121),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: cellWidth);
    label.paint(canvas, Offset(left, top + cellHeight + 4));
    label.dispose();
  }
  final picture = recorder.endRecording();
  final sheet = await tester.runAsync(
    () => picture.toImage(width.ceil(), height.ceil()),
  );
  picture.dispose();
  await writePng(tester, sheet!, path);
  sheet.dispose();
}

/// Gives the test's view a notch and home bar: [padding] is set as both its padding and its view
/// padding, in logical pixels at the view's pixel ratio, until the test ends. Zero sets nothing.
void setViewPadding(WidgetTester tester, EdgeInsets padding) {
  if (padding == EdgeInsets.zero) return;
  final ratio = tester.view.devicePixelRatio;
  final fake = FakeViewPadding(
    left: padding.left * ratio,
    top: padding.top * ratio,
    right: padding.right * ratio,
    bottom: padding.bottom * ratio,
  );
  tester.view
    ..padding = fake
    ..viewPadding = fake;
  addTearDown(() {
    tester.view
      ..resetPadding()
      ..resetViewPadding();
  });
}

/// The test's fake time now, in microseconds on the same scale as a frame's timestamp.
///
/// A test draws a frame only when one was asked for, so the last frame's timestamp stops while
/// every engine on screen is asleep. Steps timed from it would then each pump further than the
/// one before; the fake clock keeps counting.
int fakeNowMicros(WidgetTester tester) =>
    tester.binding.clock.now().microsecondsSinceEpoch;
