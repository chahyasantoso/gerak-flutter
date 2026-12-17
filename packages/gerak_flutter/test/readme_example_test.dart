import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

// The example in README.md, word for word.
class Bouncy extends StatefulWidget {
  const Bouncy({super.key});

  @override
  State<Bouncy> createState() => _BouncyState();
}

class _BouncyState extends State<Bouncy> {
  final clock = FrameClock();
  final writer = WidgetWriter();
  late final engine = createEngine<GerakNode>(clock: clock, writer: writer);
  final box = GerakNode(name: 'box');
  late final element = engine.element(box, const {'x': 0, 'scale': 1});

  void _poke() {
    element.run(springTo, const SpringToParams(to: {'x': 120}));
    element.run(kick, const KickParams(speed: {'scale': 3}), lane: 'pop');
  }

  @override
  void dispose() {
    engine.dispose();
    clock.stop();
    box.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: _poke,
    child: Moved(
      node: box,
      child: Container(width: 80, height: 80, color: const Color(0xFF38BDF8)),
    ),
  );
}

void main() {
  testWidgets(
    'the README example runs, and stops cleanly when unmounted mid-motion',
    (tester) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: Bouncy()),
        ),
      );
      await tester.tap(find.byType(Bouncy));
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.takeException(), isNull);
      // Unmounting mid-motion disposes the engine, so nothing is written after dispose.
      await tester.tap(find.byType(Bouncy));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
    },
  );
}
