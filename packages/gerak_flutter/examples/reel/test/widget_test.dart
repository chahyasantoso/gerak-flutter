import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:provider/provider.dart';
import 'package:reel/app.dart';
import 'package:reel/src/domain/reel_script.dart';
import 'package:reel/src/motion/reel_stage.dart';
import 'package:reel/src/state/reel_controller.dart';
import 'package:reel/src/ui/reel_page.dart';

void main() {
  late FrameClock clock;
  const view = Size(800, 640);

  setUp(() {
    clock = FrameClock(
      now: () =>
          TestWidgetsFlutterBinding
              .instance
              .currentSystemFrameTimeStamp
              .inMicroseconds /
          1000,
    );
  });

  Future<void> show(WidgetTester tester, {bool reduced = false}) async {
    tester.view.physicalSize = view;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ReelApp(clock: clock, reduced: reduced));
    await tester.pump();
  }

  ReelStage stageOf(WidgetTester tester) =>
      tester.element(find.byType(ReelPage)).read<ReelStage>();
  ReelController controllerOf(WidgetTester tester) =>
      tester.element(find.byType(ReelPage)).read<ReelController>();

  /// Pumps [ms] of frames, so the timeline steps as it would on screen.
  Future<void> run(WidgetTester tester, double ms) async {
    for (var t = 0.0; t < ms; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  testWidgets('plays once through and stops on the last frame', (tester) async {
    await show(tester);
    final controller = controllerOf(tester);
    expect(controller.state.playing, isTrue);
    expect(find.text('Playing'), findsOneWidget);
    await run(tester, 800);
    expect(
      stageOf(tester).parts.letters.first.pose['opacity'],
      closeTo(1, 0.01),
    );
    await run(tester, Script.lengthMs);
    expect(controller.state.finished, isTrue);
    expect(controller.state.playing, isFalse);
    expect(find.text('Finished'), findsOneWidget);
    expect(stageOf(tester).timeline.time, Script.lengthMs);
  });

  testWidgets('a tap on the frame at the end plays it again', (tester) async {
    await show(tester);
    await run(tester, Script.lengthMs + 100);
    await tester.tap(find.text('g'));
    await tester.pump();
    await run(tester, 100);
    expect(controllerOf(tester).state.playing, isTrue);
    expect(stageOf(tester).timeline.time, lessThan(300));
  });

  testWidgets('replay goes back to the start', (tester) async {
    await show(tester);
    await run(tester, 1500);
    await tester.tap(find.text('Replay'));
    await tester.pump();
    await run(tester, 50);
    expect(stageOf(tester).timeline.time, lessThan(100));
    expect(controllerOf(tester).state.playing, isTrue);
  });

  testWidgets('reduced motion shows the last frame, still', (tester) async {
    await show(tester, reduced: true);
    final stage = stageOf(tester);
    expect(stage.timeline.time, Script.lengthMs);
    expect(find.text('Finished'), findsOneWidget);
    await run(tester, 500);
    expect(stage.timeline.time, Script.lengthMs);
  });

  testWidgets('lays out without errors in tiny, empty and short windows', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    // An empty window first, as a desktop window can have on its first frame, then smaller
    // than the margins, then a narrow phone, then wide and very short.
    for (final size in const [
      Size(0, 0),
      Size(20, 20),
      Size(120, 300),
      Size(360, 640),
      Size(1200, 160),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(ReelApp(clock: clock));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull, reason: 'at $size');
    }
    // And when the window shrinks while it plays.
    tester.view.physicalSize = const Size(800, 640);
    await tester.pumpWidget(ReelApp(clock: clock));
    await tester.pump(const Duration(milliseconds: 300));
    tester.view.physicalSize = const Size(10, 10);
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('draws nothing out of place', (tester) async {
    final report = await checkScene(
      tester,
      () => ReelApp(clock: FrameClock()),
      SceneScript.parse('{"steps": [{"wait": 3600}]}'),
      size: view,
    );
    expect(report.clean, isTrue, reason: '$report');
  });

  testWidgets('renders the same frames twice, with a contact sheet', (
    tester,
  ) async {
    final temp = Directory.systemTemp.createTempSync('reel');
    addTearDown(() => temp.deleteSync(recursive: true));
    final report = await renderReel(
      tester,
      () => ReelApp(clock: FrameClock()),
      ms: Script.lengthMs,
      fps: 10,
      out: '${temp.path}/frames',
      verify: true,
      sheet: '${temp.path}/sheet.png',
      size: view,
    );
    expect(report.clean, isTrue, reason: '$report');
    expect(report.same, isTrue);
    expect(report.frames, 35);
    expect(File('${temp.path}/sheet.png').existsSync(), isTrue);
  });
}
