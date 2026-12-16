import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/tools.dart' show formatNumber;

import '../clock.dart';
import 'capture.dart';

/// What [renderReel] made.
final class ReelReport {
  /// True when there were no errors and, with `verify`, both renders drew the same frames.
  final bool clean;

  /// Errors thrown while rendering, with the frame they happened in.
  final List<String> errors;

  /// How many frames were rendered.
  final int frames;

  /// The folder the PNG frames are in, named `frame-00000.png` and on.
  final String out;

  /// Whether the app was rendered a second time to compare the frames.
  final bool verified;

  /// With `verify`: whether the second render drew every frame the same; null without it.
  final bool? same;

  /// With `verify`: the frames the second render drew differently.
  final List<String> differences;

  /// The MP4's path, when one was asked for and ffmpeg made it.
  final String? mp4;

  /// The contact sheet's path, when one was asked for.
  final String? sheet;

  const ReelReport({
    required this.clean,
    required this.errors,
    required this.frames,
    required this.out,
    required this.verified,
    required this.same,
    required this.differences,
    this.mp4,
    this.sheet,
  });

  /// The report as JSON-friendly data, for a test or an agent to print.
  Map<String, Object?> toJson() => {
    'clean': clean,
    'errors': errors,
    'frames': frames,
    'out': out,
    'verified': verified,
    'same': ?same,
    'differences': differences,
    'mp4': ?mp4,
    'sheet': ?sheet,
  };

  @override
  String toString() => [
    '${clean ? 'clean' : 'not clean'}: $frames frames in $out',
    if (verified)
      same == true
          ? 'verified: both renders drew the same frames'
          : 'verified: renders differ',
    ...differences.map((d) => '  $d'),
    ...errors.map((e) => 'error: $e'),
    if (mp4 != null) 'mp4: $mp4',
    if (sheet != null) 'sheet: $sheet',
  ].join('\n');
}

/// Renders the app that [app] builds frame by frame for [ms] at [fps] on the test's fake clock,
/// writing each frame to [out] as `frame-00000.png` and on. With [mp4], joins them into an H.264
/// video with ffmpeg. With [verify], renders a second time from a fresh app and reports each frame
/// that differs: a reel that differs has motion that depends on something other than its time.
/// With [sheet], writes a contact sheet of up to [sheetFrames] frames spread over the reel.
///
/// Call it inside `testWidgets`. Every `FrameClock` reads the test's frame time while it runs.
Future<ReelReport> renderReel(
  WidgetTester tester,
  Widget Function() app, {
  required double ms,
  required String out,
  double fps = 60,
  bool verify = false,
  String? mp4,
  String? sheet,
  int sheetFrames = 12,
  Size size = const Size(800, 600),
  bool loadFonts = true,
}) async {
  final errors = <String>[];
  final count = (ms * fps / 1000).floor() + 1;
  final frameMicros = 1e6 / fps;
  final sampled = <int>{
    for (var i = 0; i < math.min(sheetFrames, count); i += 1)
      sheetFrames <= 1
          ? 0
          : (i * (count - 1) / (math.min(sheetFrames, count) - 1)).round(),
  };
  final dir = Directory(out)..createSync(recursive: true);
  for (final old in dir.listSync().whereType<File>()) {
    if (RegExp(r'frame-\d{5}\.png$').hasMatch(old.path)) old.deleteSync();
  }

  void takeErrors(int frame) {
    for (
      var error = tester.takeException();
      error != null;
      error = tester.takeException()
    ) {
      errors.add('frame $frame: $error');
    }
  }

  String name(int frame) => 'frame-${frame.toString().padLeft(5, '0')}';

  Future<List<String>> render({
    required bool write,
    List<CapturedFrame>? keep,
  }) async {
    final key = GlobalKey();
    final hashes = <String>[];
    await tester.pumpWidget(captureBoundary(key, app()));
    final start = tester.binding.currentSystemFrameTimeStamp.inMicroseconds;
    for (var frame = 0; frame < count; frame += 1) {
      if (frame > 0) {
        final target = start + (frame * frameMicros).round();
        final now = tester.binding.currentSystemFrameTimeStamp.inMicroseconds;
        await tester.pump(Duration(microseconds: math.max(0, target - now)));
      }
      takeErrors(frame);
      final image = await captureBoundaryImage(tester, key);
      hashes.add(await pixelHash(tester, image));
      if (write) {
        await writePng(tester, image, '${dir.path}/${name(frame)}.png');
      }
      if (keep != null && sampled.contains(frame)) {
        keep.add(
          CapturedFrame(
            image,
            '${name(frame)} · ${formatNumber(frame * 1000 / fps)} ms',
          ),
        );
      } else {
        image.dispose();
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
    FrameClock.debugCancelPending();
    return hashes;
  }

  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  final binding = tester.binding;
  FrameClock.debugNowOverride = () =>
      binding.currentSystemFrameTimeStamp.inMicroseconds / 1000;
  final kept = <CapturedFrame>[];
  try {
    if (loadFonts) await loadSdkFonts(tester);
    final first = await render(write: true, keep: sheet == null ? null : kept);
    final differences = <String>[];
    bool? same;
    if (verify) {
      final second = await render(write: false);
      final differing = [
        for (var i = 0; i < count; i += 1)
          if (first[i] != second[i]) i,
      ];
      same = differing.isEmpty;
      for (final frame in differing.take(10)) {
        differences.add(
          'frame $frame (${formatNumber(frame * 1000 / fps)} ms) differed on the second render',
        );
      }
      if (differing.length > 10) {
        differences.add('and ${differing.length - 10} more frames');
      }
    }
    if (sheet != null) await writeSheet(tester, kept, sheet);
    String? video;
    if (mp4 != null) {
      final result = await tester
          .runAsync(
            () => Process.run('ffmpeg', [
              '-y',
              '-loglevel',
              'error',
              '-framerate',
              formatNumber(fps),
              '-i',
              '${dir.path}/frame-%05d.png',
              '-vf',
              'pad=ceil(iw/2)*2:ceil(ih/2)*2',
              '-c:v',
              'libx264',
              '-pix_fmt',
              'yuv420p',
              mp4,
            ]),
          )
          .catchError((Object error) => null);
      if (result == null) {
        errors.add(
          'mp4: could not run ffmpeg; install it, or leave mp4 out and use the PNG frames',
        );
      } else if (result.exitCode != 0) {
        errors.add('mp4: ffmpeg failed: ${'${result.stderr}'.trim()}');
      } else {
        video = mp4;
      }
    }
    return ReelReport(
      clean: errors.isEmpty && same != false,
      errors: errors,
      frames: count,
      out: dir.path,
      verified: verify,
      same: same,
      differences: differences,
      mp4: video,
      sheet: sheet,
    );
  } finally {
    FrameClock.debugNowOverride = null;
    for (final shot in kept) {
      shot.image.dispose();
    }
  }
}
