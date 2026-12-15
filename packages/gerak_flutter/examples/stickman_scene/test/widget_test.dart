import 'package:stickman_scene/app.dart';
import 'package:stickman_scene/src/domain/scene_script.dart';
import 'package:stickman_scene/src/motion/scene_stage.dart';
import 'package:stickman_scene/src/state/scene_controller.dart';
import 'package:stickman_scene/src/ui/scene_frame.dart';
import 'package:stickman_scene/src/ui/scene_page.dart';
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
    await tester.pumpWidget(SceneApp(clock: clock, reduced: reduced));
    await tester.pump();
  }

  SceneStage stageOf(WidgetTester tester) =>
      tester.element(find.byType(ScenePage)).read<SceneStage>();
  SceneController controllerOf(WidgetTester tester) =>
      tester.element(find.byType(ScenePage)).read<SceneController>();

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
      await tester.pumpWidget(SceneApp(clock: FrameClock()));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull, reason: 'at $size');
    }
  });

  testWidgets('walks him in, through the portal, onto the sunset', (
    tester,
  ) async {
    await show(tester);
    final stage = stageOf(tester);
    final controller = controllerOf(tester);
    expect(controller.state.playing, isTrue);
    expect(find.text(Script.label1), findsOneWidget);
    expect(find.text(Script.caption2), findsOneWidget);
    await run(tester, 600);
    expect(controller.state.beat.name, 'walk');
    expect(stage.parts.man.rig.pose['x']!, greaterThan(-50));
    await run(tester, Script.stillMs - 600);
    expect(controller.state.beat.name, 'wave');
    expect(find.text('Beat: wave   Loops: 0'), findsOneWidget);
    expect(stage.parts.man.rig.pose['x'], closeTo(560, 1));
    expect(stage.parts.scene2.pose['opacity'], closeTo(1, 0.01));
  });

  testWidgets('loops, and counts each loop', (tester) async {
    await show(tester);
    await run(tester, Script.cycleMs + 200);
    final controller = controllerOf(tester);
    expect(controller.state.loops, 1);
    expect(controller.state.beat.name, 'walk');
    expect(stageOf(tester).timeline.playing, isTrue);
  });

  testWidgets('a tap on the frame pauses, and another plays on', (
    tester,
  ) async {
    await show(tester);
    final stage = stageOf(tester);
    await run(tester, 400);
    await tester.tap(find.byType(SceneFrame));
    await tester.pump();
    expect(controllerOf(tester).state.playing, isFalse);
    final held = stage.timeline.time;
    await run(tester, 400);
    expect(stage.timeline.time, held);
    await tester.tap(find.byType(SceneFrame));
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
    expect(controllerOf(tester).state.beat.name, 'walk');
    expect(stage.timeline.playing, isTrue);
  });

  testWidgets('with reduced motion it shows one still frame', (tester) async {
    await show(tester, reduced: true);
    final stage = stageOf(tester);
    await run(tester, 1000);
    expect(stage.timeline.playing, isFalse);
    expect(stage.timeline.time, Script.stillMs);
    expect(stage.parts.man.rig.pose['x'], closeTo(560, 1));
    expect(stage.parts.ribbon.pose['draw'], closeTo(1, 0.01));
  });

  testWidgets('a full loop draws nothing out of place', (tester) async {
    final report = await checkScene(
      tester,
      () => SceneApp(clock: FrameClock()),
      SceneScript.parse('{"steps": [{"wait": 5800}]}'),
      size: view,
      // The second scene is a backdrop that covers the first scene's words on purpose, and the
      // two strokes span the frame, so each rests over some words by design.
      allowOverlap: const {
        'scene 2',
        'label 2',
        'caption 2',
        'leap trail',
        'ribbon',
      },
    );
    expect(report.clean, isTrue, reason: '$report');
    expect(report.moved, greaterThan(10));
  });
}
