import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:landscape/app.dart';
import 'package:landscape/src/motion/landscape_stage.dart';
import 'package:landscape/src/state/landscape_controller.dart';
import 'package:landscape/src/ui/landscape_page.dart';
import 'package:landscape/src/ui/parts/lake.dart';
import 'package:provider/provider.dart';

void main() {
  late FrameClock clock;
  // The same shape as the scene, so the scene fills the view at scale 1.
  const view = Size(1280, 720);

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
    await tester.pumpWidget(LandscapeApp(clock: clock, reduced: reduced));
    await tester.pump();
  }

  LandscapeStage stageOf(WidgetTester tester) =>
      tester.element(find.byType(LandscapePage)).read<LandscapeStage>();
  LandscapeController controllerOf(WidgetTester tester) =>
      tester.element(find.byType(LandscapePage)).read<LandscapeController>();

  Future<void> run(WidgetTester tester, double ms) async {
    for (var t = 0.0; t < ms; t += 16) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  testWidgets('a tap on the sky sends a gust', (tester) async {
    await show(tester);
    await tester.tapAt(const Offset(640, 120));
    await run(tester, 200);
    expect(controllerOf(tester).state.gusts, 1);
    expect(
      stageOf(tester).lanterns.first.node.pose['rotate']!.abs(),
      greaterThan(4),
    );
  });

  testWidgets('a drag on the pond leaves rings that fade out', (tester) async {
    await show(tester);
    final gesture = await tester.startGesture(const Offset(300, 600));
    for (var x = 300.0; x <= 500; x += 25) {
      await gesture.moveTo(Offset(x, 600));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pump();
    final rings = find.byType(WaterRingShape);
    expect(rings, findsAtLeastNWidgets(5));
    expect(controllerOf(tester).state.rings, rings.evaluate().length);
    await run(tester, 1300);
    expect(rings, findsNothing);
  });

  testWidgets('with reduced motion the scene holds still', (tester) async {
    await show(tester, reduced: true);
    final stage = stageOf(tester);
    final x = stage.bike.node.pose['x'];
    await tester.tapAt(const Offset(640, 120));
    await tester.tapAt(const Offset(400, 620));
    await run(tester, 1000);
    expect(stage.bike.node.pose['x'], x);
    expect(find.byType(WaterRingShape), findsNothing);
  });

  testWidgets('a gust and a drag draw nothing out of place', (tester) async {
    final report = await checkScene(
      tester,
      () => LandscapeApp(clock: FrameClock()),
      SceneScript.parse('''
        {"steps": [
          {"wait": 300},
          {"tap": {"key": "sky"}},
          {"wait": 600},
          {"drag": {"key": "pond"}, "by": [220, 20], "ms": 300},
          {"wait": 1500}
        ]}
      '''),
      size: view,
    );
    expect(report.clean, isTrue, reason: '$report');
    expect(report.moved, greaterThan(50));
  });
}
