import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:lists/app.dart';
import 'package:lists/src/domain/list_geometry.dart';
import 'package:lists/src/motion/helix_stage.dart';
import 'package:lists/src/ui/helix_section.dart';
import 'package:provider/provider.dart';

void main() {
  late FrameClock clock;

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

  Future<void> show(WidgetTester tester) async {
    tester.view.physicalSize = const Size(600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ListsApp(clock: clock, count: 12));
    await tester.pumpAndSettle();
  }

  /// The pose of the node named [name].
  Pose poseOf(WidgetTester tester, String name) => tester
      .widgetList<Moved>(find.byType(Moved))
      .firstWhere((moved) => moved.node.name == name)
      .node
      .pose;

  testWidgets(
    'the animated list springs in, throws a deleted item out, and adds at the top',
    (tester) async {
      tester.view.physicalSize = const Size(600, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ListsApp(clock: clock, count: 12));
      await tester.pump(const Duration(milliseconds: 32));
      // Items come in one after another from the side.
      expect(
        poseOf(tester, 'item 1')['x']!,
        lessThan(poseOf(tester, 'item 5')['x']!),
      );
      await tester.pumpAndSettle();
      expect(poseOf(tester, 'item 5')['x'], closeTo(0, 0.5));

      await tester.tap(find.byTooltip('Delete Water the plants'));
      await tester.pump(const Duration(milliseconds: 120));
      // Still there while it flies out.
      expect(find.text('Water the plants'), findsOneWidget);
      expect(poseOf(tester, 'item 1')['x']!, greaterThan(20));
      await tester.pumpAndSettle();
      expect(find.text('Water the plants'), findsNothing);
      expect(poseOf(tester, 'item 2')['y'] ?? 0, closeTo(0, 0.5));

      await tester.tap(find.byTooltip('Add an item'));
      await tester.pumpAndSettle();
      expect(find.text('Item 13'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Item 13')).dy,
        lessThan(tester.getTopLeft(find.text('Item 2')).dy),
      );
    },
  );

  testWidgets('the cover flow poses a real ListView by its scroll', (
    tester,
  ) async {
    await show(tester);
    await tester.tap(find.text('Cover flow'));
    await tester.pumpAndSettle();
    expect(poseOf(tester, 'cover 1')['scale'], 1);
    expect(poseOf(tester, 'cover 3')['scale']!, lessThan(1));
    expect(poseOf(tester, 'cover 3')['rotateX']!, isNot(0));

    final extent = const ListGeometry().extent;
    await tester.drag(find.text('Water the plants'), Offset(0, -2 * extent));
    await tester.pumpAndSettle();
    expect(poseOf(tester, 'cover 3')['scale'], closeTo(1, 0.02));
    expect(poseOf(tester, 'cover 1')['scale']!, lessThan(1));
  });

  testWidgets('the helix turns with native scrolling and snaps to an item', (
    tester,
  ) async {
    await show(tester);
    await tester.tap(find.text('Helix'));
    await tester.pumpAndSettle();
    final stage = Provider.of<HelixStage>(
      tester.element(find.byType(HelixSection)),
      listen: false,
    );
    expect(stage.spin, 0);
    expect(find.text('Water the plants'), findsOneWidget);

    await tester.fling(
      find.byKey(const Key('helix scroller')),
      const Offset(0, -150),
      900,
    );
    await tester.pumpAndSettle();
    expect(stage.spin, greaterThan(1));
    expect(stage.spin, closeTo(stage.spin.roundToDouble(), 1e-6));
    final front = stage.spin.round();
    expect(stage.cards.map((card) => card.index), contains(front));
    expect(poseOf(tester, 'helix $front')['depth'], closeTo(0, 1e-6));
  });

  testWidgets(
    'a delete never shows the item below in its new place before it slides',
    (tester) async {
      await show(tester);
      final start = tester.getTopLeft(find.text('Item 2')).dy;
      await tester.tap(find.byTooltip('Delete Water the plants'));
      final seen = <double>[];
      for (var frame = 0; frame < 90; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        seen.add(tester.getTopLeft(find.text('Item 2')).dy);
      }
      // ignore: avoid_print
      print(seen.map((y) => y.toStringAsFixed(1)).join(' '));
      // It only ever rises, from its old place to its new one.
      expect(seen.first, closeTo(start, 0.5));
      for (var i = 1; i < seen.length; i++) {
        expect(
          seen[i],
          lessThanOrEqualTo(seen[i - 1] + 0.5),
          reason: 'frame $i',
        );
      }
      expect(seen.last, closeTo(start - const ListGeometry().extent, 0.5));
    },
  );

  testWidgets('a new item never shows at rest before it springs in', (
    tester,
  ) async {
    await show(tester);
    await tester.tap(find.byTooltip('Add an item'));
    await tester.pump();
    expect(poseOf(tester, 'item 13')['opacity'], 0);
  });
}
