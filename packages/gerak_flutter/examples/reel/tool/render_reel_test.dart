// Renders the reel to PNG frames, a contact sheet and an MP4, and checks a second render draws the
// same frames. Run it from this folder with:
//
//   flutter test tool/render_reel_test.dart
//
// Everything goes to build/reel/. The MP4 needs ffmpeg on the PATH; without it, the frames and the
// sheet are still written.
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:reel/app.dart';
import 'package:reel/src/domain/reel_script.dart';

void main() {
  testWidgets('render the reel', (tester) async {
    const out = 'build/reel';
    final ffmpeg = _hasFfmpeg();
    final report = await renderReel(
      tester,
      () => ReelApp(clock: FrameClock()),
      ms: Script.lengthMs,
      fps: 30,
      out: '$out/frames',
      verify: true,
      sheet: '$out/sheet.png',
      mp4: ffmpeg ? '$out/reel.mp4' : null,
      size: const Size(800, 640),
    );
    // ignore: avoid_print
    print(report);
    if (!ffmpeg) {
      // ignore: avoid_print
      print('ffmpeg was not found, so no MP4 was made.');
    }
    expect(report.clean, isTrue, reason: '$report');
  }, timeout: const Timeout(Duration(minutes: 5)));
}

// Run synchronously: a test's fake clock never lets a real process's future complete.
bool _hasFfmpeg() {
  try {
    final result = Process.runSync('ffmpeg', ['-version']);
    return result.exitCode == 0;
  } on ProcessException {
    return false;
  }
}
