import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

void main() {
  testWidgets('a scheduled tick runs once at the next frame', (tester) async {
    final clock = FrameClock();
    var ticks = 0;
    void tick() => ticks += 1;
    clock.schedule(tick);
    clock.schedule(tick);
    expect(ticks, 0);
    await tester.pump();
    expect(ticks, 1);
    await tester.pump();
    expect(ticks, 1);
  });

  testWidgets('drives an engine frame by frame until the motion settles', (
    tester,
  ) async {
    var now = 0.0;
    final clock = FrameClock(now: () => now);
    final engine = createEngine(clock: clock, writer: WidgetWriter());
    final node = GerakNode();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Moved(node: node, child: const SizedBox(width: 10, height: 10)),
      ),
    );
    engine
        .element(node, const {'x': 0})
        .run(springTo, const SpringToParams(to: {'x': 80}));
    var frames = 0;
    while (frames < 300) {
      now += 1000 / 60;
      await tester.pump(const Duration(microseconds: 16667));
      frames += 1;
      if (!tester.binding.hasScheduledFrame) break;
    }
    expect(node.pose['x'], closeTo(80, 0.01));
    expect(frames, lessThan(300));
  });
}
