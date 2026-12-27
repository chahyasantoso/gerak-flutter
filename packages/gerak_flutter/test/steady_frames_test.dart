import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

class _Binding extends AutomatedTestWidgetsFlutterBinding with SteadyFrames {}

void main() {
  final binding = _Binding();

  /// How far apart the frames are drawn, in microseconds, on a screen that refreshes every
  /// [refresh] microseconds while something keeps moving.
  Set<int> gaps(int refresh, {required Duration from}) {
    final drawn = <int>[];
    late int next;
    void move(Duration _) {
      drawn.add(binding.currentSystemFrameTimeStamp.inMicroseconds);
      next = binding.scheduleFrameCallback(move);
    }

    next = binding.scheduleFrameCallback(move);
    for (var i = 0; i < 24; i++) {
      binding
        ..handleBeginFrame(from + Duration(microseconds: refresh * i))
        ..handleDrawFrame();
    }
    binding.cancelFrameCallbackWithId(next);
    return {for (var i = 1; i < drawn.length; i++) drawn[i] - drawn[i - 1]};
  }

  testWidgets('draws every second refresh at 120 Hz', (tester) async {
    expect(gaps(8333, from: const Duration(seconds: 10)), {16666});
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('draws each refresh at 90 and 60 Hz', (tester) async {
    expect(gaps(11111, from: const Duration(seconds: 20)), {11111});
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('leaves other platforms as they are', (tester) async {
    expect(gaps(8333, from: const Duration(seconds: 30)), {8333});
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
