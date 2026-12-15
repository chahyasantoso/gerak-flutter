import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';
import 'package:provider/provider.dart';
import 'package:stickman_scroll/app.dart';
import 'package:stickman_scroll/src/domain/chapters.dart';
import 'package:stickman_scroll/src/domain/story_poses.dart';
import 'package:stickman_scroll/src/motion/story_stage.dart';
import 'package:stickman_scroll/src/state/story_controller.dart';
import 'package:stickman_scroll/src/ui/story_page.dart';

void main() {
  late FrameClock clock;
  const view = Size(1000, 800);
  const frame = StoryFrame(1000, 800);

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
    await tester.pumpWidget(StoryApp(clock: clock, reduced: reduced));
    await tester.pump();
    // The first card's reveal spring settles well inside this.
    await tester.pump(const Duration(milliseconds: 1500));
  }

  StoryStage stageOf(WidgetTester tester) =>
      tester.element(find.byType(StoryPage)).read<StoryStage>();
  StoryController controllerOf(WidgetTester tester) =>
      tester.element(find.byType(StoryPage)).read<StoryController>();
  ScrollPosition scrollOf(WidgetTester tester) =>
      tester.state<ScrollableState>(find.byType(Scrollable)).position;

  /// Scrolls to share [u] of the page and lets the springs settle.
  Future<void> scrollTo(WidgetTester tester, double u) async {
    final position = scrollOf(tester);
    position.jumpTo(position.maxScrollExtent * u);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
  }

  void expectPose(Pose actual, Pose expected) {
    for (final MapEntry(:key, :value) in expected.entries) {
      expect(actual[key] ?? 0, closeTo(value, 0.01), reason: key);
    }
  }

  testWidgets(
    'at the top the first card is in and the stickman stands ready to walk',
    (tester) async {
      await show(tester);
      final stage = stageOf(tester);
      expect(controllerOf(tester).state.revealed, {0});
      expectPose(stage.cards[0].node.pose, {'y': 0, 'opacity': 1, 'scale': 1});
      expect(stage.cards[1].node.pose['opacity'], 0);
      expectPose(stage.rig.node.pose, rigPose(0, frame));
      expect(find.text('Motion that carries its momentum.'), findsOneWidget);
    },
  );

  testWidgets(
    'scrolling plays the story, and scrolling back plays it backwards',
    (tester) async {
      await show(tester);
      final stage = stageOf(tester);
      for (final u in [0.2, 0.4, 0.54, 0.8, 1.0, 0.3, 0.0]) {
        await scrollTo(tester, u);
        expectPose(stage.progress.node.pose, progressPose(u));
        expectPose(stage.torso.node.pose, torsoPose(u));
        expectPose(stage.frontThigh.node.pose, thighPose(u, Legs.frontUpper));
        expectPose(stage.comet.node.pose, cometPose(u, frame));
        expectPose(stage.horizon.node.pose, horizonPose(u));
        // The rig is the scroll pose plus the landing bump, which has settled by now.
        expectPose(stage.rig.node.pose, rigPose(u, frame));
      }
    },
  );

  testWidgets(
    'each chapter comes in as it scrolls into view, and the landing bumps once',
    (tester) async {
      await show(tester);
      final stage = stageOf(tester);
      final controller = controllerOf(tester);
      final position = scrollOf(tester);
      // The landing chapter's top a little past a third of the way up the view.
      position.jumpTo(800.0 * landingChapter - 800 * 0.4);
      await tester.pump();
      expect(controller.state.revealed, containsAll([landingChapter]));
      expect(controller.state.landed, isTrue);
      final rest = rigPose(
        position.pixels / position.maxScrollExtent,
        frame,
      )['y']!;
      await tester.pump(const Duration(milliseconds: 80));
      expect(stage.rig.node.pose['y']!, greaterThan(rest + 3));
      await scrollTo(tester, 1);
      expect(controller.state.revealed, {0, 1, 2, 3});
      for (final card in stage.cards) {
        expectPose(card.node.pose, {'y': 0, 'opacity': 1, 'scale': 1});
      }
    },
  );

  testWidgets(
    'a tap on the stickman whips the scarf and hops him, then he settles',
    (tester) async {
      await show(tester);
      final stage = stageOf(tester);
      final rig = stage.rig.node.pose;
      await tester.tapAt(Offset(rig['x']!, frame.hip - 20));
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        stage.scarf.node.pose['rotate']!,
        lessThan(scarfPose(0)['rotate']! - 5),
      );
      expect(stage.rig.node.pose['y']!, lessThan(-2));
      await tester.pump(const Duration(seconds: 3));
      expectPose(stage.scarf.node.pose, scarfPose(0));
      expectPose(stage.rig.node.pose, rigPose(0, frame));
    },
  );

  testWidgets(
    'hovering the stickman blends a pose over the scroll and hands back',
    (tester) async {
      await show(tester);
      final stage = stageOf(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: const Offset(5, 5));
      await mouse.moveTo(Offset(stage.rig.node.pose['x']!, frame.hip - 20));
      await tester.pump(const Duration(milliseconds: 800));
      expect(controllerOf(tester).state.rigHovered, isTrue);
      expect(stage.backUpperArm.node.pose['rotate'], closeTo(148, 2));
      expect(stage.rig.node.pose['scaleX'], closeTo(1.08, 0.01));
      await mouse.moveTo(const Offset(5, 5));
      await tester.pump(const Duration(milliseconds: 800));
      expectPose(stage.backUpperArm.node.pose, upperArmPose(0, Arms.back));
      expectPose(stage.rig.node.pose, rigPose(0, frame));
    },
  );

  testWidgets('the last card takes the reader back to the top', (tester) async {
    await show(tester);
    await scrollTo(tester, 1);
    await tester.tap(find.bySemanticsLabel('Back to top ↑'));
    // Fixed pumps: the companion floats for ever, so the page never settles.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(scrollOf(tester).pixels, 0);
    expectPose(stageOf(tester).rig.node.pose, rigPose(0, frame));
  });

  testWidgets(
    'with reduced motion the cards are in place and nothing follows the scroll',
    (tester) async {
      await show(tester, reduced: true);
      final stage = stageOf(tester);
      await scrollTo(tester, 0.6);
      for (final card in stage.cards) {
        expectPose(card.node.pose, {'y': 0, 'opacity': 1, 'scale': 1});
      }
      expect(stage.rig.node.pose['rotate'], 0);
      expect(stage.progress.node.pose['scaleX'], 0);
    },
  );

  testWidgets('scrolling the story draws nothing out of place', (tester) async {
    final report = await checkScene(
      tester,
      () => StoryApp(clock: FrameClock()),
      SceneScript.parse('''{"steps": [
        {"wait": 600},
        {"drag": {"text": "Motion that carries its momentum."}, "by": [0, -700], "ms": 900},
        {"wait": 600},
        {"drag": {"text": "Crouch, launch, and cross worlds."}, "by": [0, -700], "ms": 900},
        {"wait": 800},
        {"drag": {"text": "Scrubbed paths meet live physics."}, "by": [0, -700], "ms": 900},
        {"wait": 800}
      ]}'''),
      size: view,
    );
    expect(report.clean, isTrue, reason: '$report');
    expect(report.moved, greaterThan(10));
  });
}
