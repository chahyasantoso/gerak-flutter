import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The boundary's picture once the GPU has caught up with the frames pumped so far.
///
/// A test's fake time never gives the GPU the real time it needs to finish a frame, so the view
/// can still show an older frame. This waits a little real time and draws again, until two
/// captures in a row are the same.
Future<ui.Image> settledImage(WidgetTester tester, GlobalKey boundary) async {
  Uint8List? last;
  ui.Image? image;
  for (var i = 0; i < 30; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump();
    final next = await tester.runAsync(() async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final captured = await render.toImage();
      final bytes = (await captured.toByteData())!.buffer.asUint8List();
      return (captured, bytes);
    });
    final (captured, bytes) = next!;
    image?.dispose();
    image = captured;
    if (last != null && _same(last, bytes)) return captured;
    last = bytes;
  }
  return image!;
}

bool _same(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
