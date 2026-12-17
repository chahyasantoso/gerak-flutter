import 'dart:io';

import 'package:bang_motion/app.dart';
import 'package:bang_motion/src/domain/bumper_script.dart';
import 'package:bang_motion/src/motion/bumper_stage.dart';
import 'package:bang_motion/src/state/bumper_controller.dart';
import 'package:bang_motion/src/ui/bumper_page.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:provider/provider.dart';

void main() {
  late FrameClock clock;
  const view = Size(1000, 760);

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
    await tester.pumpWidget(BumperApp(clock: clock, reduced: reduced));
    await tester.pump();
  }

  BumperStage stageOf(WidgetTester tester) =>
      tester.element(find.byType(BumperPage)).read<BumperStage>();
  BumperController controllerOf(WidgetTester tester) =>
      tester.element(find.byType(BumperPage)).read<BumperController>();

  /// Pumps [ms] of frames, so the timeline steps as it would on screen.
  Future<void> run(WidgetTester tester, double ms) async {
    for (var t = 0.0; t < ms; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  testWidgets('lays out without errors in tiny, empty and short windows', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    for (final size in const [
      Size(0, 0),
      Size(20, 20),
      Size(120, 300),
      Size(360, 640),
      Size(1200, 160),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(BumperApp(clock: FrameClock()));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull, reason: 'at $size');
    }
  });

  testWidgets('plays the title in, then the accents', (tester) async {
    await show(tester);
    final stage = stageOf(tester);
    final controller = controllerOf(tester);
    expect(controller.state.playing, isTrue);
    for (final char in Script.letters) {
      expect(find.text(char), findsOneWidget);
    }
    await run(tester, 600);
    expect(controller.state.beat.name, 'title');
    expect(stage.parts.letters.first.pose['opacity'], closeTo(1, 0.01));
    await run(tester, 1600);
    expect(controller.state.beat.name, 'accents');
    expect(find.text('Beat: accents   Loops: 0'), findsOneWidget);
    expect(stage.parts.dot.pose['x'], closeTo(430, 1));
  });

  testWidgets('loops, and counts each loop', (tester) async {
    await show(tester);
    await run(tester, Script.cycleMs + 200);
    final controller = controllerOf(tester);
    expect(controller.state.loops, 1);
    expect(controller.state.beat.name, 'title');
    expect(stageOf(tester).timeline.playing, isTrue);
  });

  testWidgets('a tap on the frame pauses, and another plays on', (
    tester,
  ) async {
    await show(tester);
    final stage = stageOf(tester);
    await run(tester, 400);
    await tester.tap(find.text('g'));
    await tester.pump();
    expect(controllerOf(tester).state.playing, isFalse);
    final held = stage.timeline.time;
    await run(tester, 400);
    expect(stage.timeline.time, held);
    await tester.tap(find.text('g'));
    await run(tester, 200);
    expect(controllerOf(tester).state.playing, isTrue);
    expect(stage.timeline.time, greaterThan(held + 100));
  });

  testWidgets('the scrubber\'s pause shows in the state', (tester) async {
    await show(tester);
    await run(tester, 300);
    await tester.tap(find.bySemanticsLabel('Pause'));
    await tester.pump();
    expect(controllerOf(tester).state.playing, isFalse);
  });

  testWidgets('restart plays from the start', (tester) async {
    await show(tester);
    await run(tester, 2400);
    await tester.tap(find.bySemanticsLabel('Restart'));
    await tester.pump();
    final stage = stageOf(tester);
    expect(stage.timeline.time, lessThan(40));
    expect(controllerOf(tester).state.beat.name, 'title');
    expect(stage.timeline.playing, isTrue);
  });

  testWidgets('with reduced motion it shows one still frame', (tester) async {
    await show(tester, reduced: true);
    final stage = stageOf(tester);
    await run(tester, 1000);
    expect(stage.timeline.playing, isFalse);
    expect(stage.timeline.time, Script.stillMs);
    for (final letter in stage.parts.letters) {
      expect(letter.pose['opacity'], closeTo(1, 0.01));
    }
  });

  testWidgets('a full loop draws nothing out of place', (tester) async {
    final report = await checkScene(
      tester,
      () => BumperApp(clock: FrameClock()),
      SceneScript.parse('{"steps": [{"wait": 5200}]}'),
      size: view,
    );
    expect(report.clean, isTrue, reason: '$report');
    expect(report.moved, greaterThan(10));
  });

  testWidgets('renders the same frames twice, with a contact sheet', (
    tester,
  ) async {
    final temp = Directory.systemTemp.createTempSync('bumper');
    addTearDown(() => temp.deleteSync(recursive: true));
    final report = await renderReel(
      tester,
      () => BumperApp(clock: FrameClock()),
      ms: Script.cycleMs,
      fps: 10,
      out: '${temp.path}/frames',
      verify: true,
      sheet: '${temp.path}/sheet.png',
      size: view,
    );
    expect(report.clean, isTrue, reason: '$report');
    expect(report.same, isTrue);
    expect(report.frames, 49);
    expect(File('${temp.path}/sheet.png').existsSync(), isTrue);
  });
}
