import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/tools.dart' show formatNumber;

import 'capture.dart';

/// Where a reel differs from its approved pictures, as `renderReel(against:)` finds it.
sealed class PictureDifference {
  /// The frame's number, from 0.
  final int frame;

  /// The frame's time in the reel, in ms.
  final double ms;

  /// Creates a [PictureDifference] at [frame].
  const PictureDifference({required this.frame, required this.ms});

  /// Machine-readable kind identifier for this difference.
  String get kind;

  /// What differs, in words.
  String get what;

  /// The difference as JSON-friendly data.
  Map<String, Object?> toJson() => {
    'kind': kind,
    'frame': frame,
    'ms': ms,
    'message': '$this',
  };

  @override
  String toString() => '${frameName(frame)} (${formatNumber(ms)} ms): $what';
}

/// A frame whose pixels differ from its approved picture.
final class ChangedPicture extends PictureDifference {
  /// The smallest rectangle with every pixel that differs in it.
  final Rect bounds;

  /// How many pixels differ.
  final int pixels;

  /// Creates a [ChangedPicture].
  const ChangedPicture({
    required super.frame,
    required super.ms,
    required this.bounds,
    required this.pixels,
  });

  @override
  String get kind => 'changed';

  @override
  String get what =>
      '$pixels ${pixels == 1 ? 'pixel differs' : 'pixels differ'} in '
      '(${bounds.left.round()}, ${bounds.top.round()})..'
      '(${bounds.right.round()}, ${bounds.bottom.round()})';

  @override
  Map<String, Object?> toJson() => {
    ...super.toJson(),
    'bounds': [bounds.left, bounds.top, bounds.right, bounds.bottom],
    'pixels': pixels,
  };
}

/// A frame of another size than its approved picture.
final class ResizedPicture extends PictureDifference {
  /// The size of the approved picture, in pixels.
  final Size approved;

  /// The size the frame has now, in pixels.
  final Size actual;

  /// Creates a [ResizedPicture].
  const ResizedPicture({
    required super.frame,
    required super.ms,
    required this.approved,
    required this.actual,
  });

  @override
  String get kind => 'resized';

  @override
  String get what => 'was ${_inWords(approved)}, is ${_inWords(actual)}';

  static String _inWords(Size size) =>
      '${size.width.round()}x${size.height.round()}';

  @override
  Map<String, Object?> toJson() => {
    ...super.toJson(),
    'approved': [approved.width, approved.height],
    'actual': [actual.width, actual.height],
  };
}

/// A frame with no approved picture.
final class NewPicture extends PictureDifference {
  /// Creates a [NewPicture].
  const NewPicture({required super.frame, required super.ms});

  @override
  String get kind => 'new';

  @override
  String get what => 'has no approved picture';
}

/// An approved picture of a frame the reel no longer has.
final class MissingPicture extends PictureDifference {
  /// Creates a [MissingPicture].
  const MissingPicture({required super.frame, required super.ms});

  @override
  String get kind => 'missing';

  @override
  String get what => 'is approved, and no longer drawn';
}

/// How many changed frames a diff sheet shows at most.
const diffSheetRows = 20;

/// Puts the frames in [drawn] in place of those in [approved], and leaves its other files alone.
void approvePictures(Directory drawn, Directory approved) {
  approved.createSync(recursive: true);
  for (final old in frameFiles(approved).values) {
    old.deleteSync();
  }
  for (final MapEntry(key: frame, value: file) in frameFiles(drawn).entries) {
    file.copySync(framePath(approved, frame));
  }
}

/// Compares the frames in [drawn] with those in [approved], in order, pixel for pixel. [msOf] gives
/// a frame's time. Where frames changed, draws the first [diffSheetRows] of them as they were, as
/// they are, and where they differ, in a picture at [sheet].
Future<List<PictureDifference>> comparePictures(
  WidgetTester tester, {
  required Directory drawn,
  required Directory approved,
  required double Function(int frame) msOf,
  required String sheet,
}) async {
  final now = frameFiles(drawn);
  final before = frameFiles(approved);
  final differences = <PictureDifference>[];
  final rows = <CapturedFrame>[];
  try {
    for (final frame in {...now.keys, ...before.keys}.toList()..sort()) {
      final ms = msOf(frame);
      switch ((before[frame], now[frame])) {
        case (null, _):
          differences.add(NewPicture(frame: frame, ms: ms));
        case (_, null):
          differences.add(MissingPicture(frame: frame, ms: ms));
        case (final was?, final drawn?):
          final a = await readPng(tester, was);
          final b = await readPng(tester, drawn);
          final difference = await _compare(tester, a, b, frame: frame, ms: ms);
          if (difference != null) differences.add(difference);
          if (difference is ChangedPicture &&
              rows.length < diffSheetRows * _columns) {
            rows
              ..add(CapturedFrame(a, '${frameName(frame)}, approved'))
              ..add(CapturedFrame(b, 'now, at ${formatNumber(ms)} ms'))
              ..add(
                CapturedFrame(
                  await _drawWhere(tester, a, b, difference.bounds),
                  difference.what,
                ),
              );
          } else {
            a.dispose();
            b.dispose();
          }
      }
    }
    await writeSheet(tester, rows, sheet, columns: _columns);
  } finally {
    for (final cell in rows) {
      cell.image.dispose();
    }
  }
  return differences;
}

// Approved, now, and where they differ.
const _columns = 3;

Future<PictureDifference?> _compare(
  WidgetTester tester,
  ui.Image approved,
  ui.Image actual, {
  required int frame,
  required double ms,
}) async {
  if (approved.width != actual.width || approved.height != actual.height) {
    return ResizedPicture(
      frame: frame,
      ms: ms,
      approved: Size(approved.width.toDouble(), approved.height.toDouble()),
      actual: Size(actual.width.toDouble(), actual.height.toDouble()),
    );
  }
  final difference = differenceBetween(
    await pixelBytes(tester, approved),
    await pixelBytes(tester, actual),
    actual.width,
  );
  if (difference == null) return null;
  return ChangedPicture(
    frame: frame,
    ms: ms,
    bounds: difference.bounds,
    pixels: difference.pixels,
  );
}

/// [actual] in pale, with each pixel that differs from [approved] in red and a frame round [bounds],
/// so a single pixel is easy to find.
Future<ui.Image> _drawWhere(
  WidgetTester tester,
  ui.Image approved,
  ui.Image actual,
  Rect bounds,
) async {
  const white = Color(0xFFFFFFFF);
  const red = Color(0xFFFF006E);
  // Any difference, in whichever colour and however small, becomes a pixel that covers fully.
  const marked = ColorFilter.matrix([
    0, 0, 0, 0, 255, //
    0, 0, 0, 0, 0, //
    0, 0, 0, 0, 110, //
    255, 255, 255, 0, 0, //
  ]);
  final recorder = ui.PictureRecorder();
  Canvas(recorder)
    ..drawColor(white, BlendMode.src)
    ..drawImage(
      actual,
      Offset.zero,
      Paint()..color = white.withValues(alpha: 0.3),
    )
    ..saveLayer(null, Paint()..colorFilter = marked)
    ..drawColor(white, BlendMode.src)
    ..drawImage(approved, Offset.zero, Paint())
    ..saveLayer(null, Paint()..blendMode = BlendMode.difference)
    ..drawColor(white, BlendMode.src)
    ..drawImage(actual, Offset.zero, Paint())
    ..restore()
    ..restore()
    ..drawRect(
      bounds.inflate(3),
      Paint()
        ..color = red
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  final picture = recorder.endRecording();
  final image = await tester.runAsync(
    () => picture.toImage(actual.width, actual.height),
  );
  picture.dispose();
  return image!;
}
