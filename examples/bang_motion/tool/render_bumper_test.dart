// Renders one loop of the bumper to PNG frames, a contact sheet and an MP4, and checks a second
// render draws the same frames. Run it from this folder with:
//
//   flutter test tool/render_bumper_test.dart
//
// Everything goes to build/bumper/. The MP4 needs ffmpeg on the PATH; without it, the frames and the
// sheet are still written.
import 'dart:io';

import 'package:bang_motion/app.dart';
import 'package:bang_motion/src/domain/bumper_script.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';

void main() {
  testWidgets('render the bumper', (tester) async {
    const out = 'build/bumper';
    final ffmpeg = _hasFfmpeg();
    final report = await renderReel(
      tester,
      () => BumperApp(clock: FrameClock()),
      ms: Script.cycleMs,
      fps: 30,
      out: '$out/frames',
      verify: true,
      sheet: '$out/sheet.png',
      mp4: ffmpeg ? '$out/bumper.mp4' : null,
      size: const Size(1000, 760),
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
