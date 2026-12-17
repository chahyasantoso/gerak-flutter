import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:lists/src/domain/list_geometry.dart';
import 'package:lists/src/motion/cover_stage.dart';

const geometry = ListGeometry(extent: 100);

void main() {
  late ManualClock clock;
  late CoverStage stage;

  setUp(() {
    clock = ManualClock();
    stage = CoverStage(clock: clock, geometry: geometry)..resize(600);
  });
  tearDown(() => stage.dispose());

  test('poses each item by its distance to the middle', () {
    final middle = stage.attach(1, 0);
    final lower = stage.attach(2, 2);
    clock.step(16);
    expect(middle.pose, geometry.poseAt(0, 600));
    expect(lower.pose, geometry.poseAt(200, 600));
  });

  test('follows the scroll, frame by frame', () {
    final item = stage.attach(1, 2);
    stage.scrollTo(200);
    clock.step(16);
    expect(item.pose['scale'], 1);
    stage.scrollTo(350);
    clock.step(16);
    expect(item.pose, geometry.poseAt(-150, 600));
  });

  test('moves with its index when an item above comes or goes', () {
    final item = stage.attach(1, 3);
    stage.place(1, 1);
    clock.step(16);
    expect(item.pose, geometry.poseAt(100, 600));
  });

  test('reposes every item when the viewport changes', () {
    final item = stage.attach(1, 1);
    stage.resize(400);
    clock.step(16);
    expect(item.pose, geometry.poseAt(100, 400));
  });

  test('takes the item out when its widget is gone', () {
    final item = stage.attach(1, 0);
    stage.detach(1);
    clock.step(16);
    expect(item.state, NodeState.removed);
  });

  testWidgets(
    'fills the progress bar with the share scrolled, and lets go of the controller',
    (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      final scroll = stage.follow(controller);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ScrollValueRefresh(
            scroll: [scroll],
            child: ListView(
              controller: controller,
              children: const [SizedBox(height: 1600)],
            ),
          ),
        ),
      );
      clock.step(16);
      expect(stage.progressNode.pose['scaleX'], 0);

      controller.jumpTo(500);
      await tester.pump();
      clock.step(16);
      expect(stage.progressNode.pose['scaleX'], closeTo(0.5, 1e-9));

      stage.unfollow(scroll);
      controller.jumpTo(1000);
      await tester.pump();
      clock.step(16);
      expect(stage.progressNode.pose['scaleX'], closeTo(0.5, 1e-9));
    },
  );
}
