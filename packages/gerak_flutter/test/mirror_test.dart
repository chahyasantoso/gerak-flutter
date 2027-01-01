import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak_flutter/testing.dart';

import 'support/drawn.dart';

/// A big plate and a small one beside it that spins as it does: one node, one element.
class _Plates extends StatefulWidget {
  /// Whether the small plate is a mirror, or a second plain [Moved] of the same node.
  final bool mirror;

  const _Plates({this.mirror = true});

  @override
  State<_Plates> createState() => _PlatesState();
}

class _PlatesState extends State<_Plates> {
  late final engine = createEngine<Object>(
    clock: FrameClock(),
    writer: WidgetWriter(),
  );
  final spin = GerakNode(name: 'plate spin');
  late final plate = engine.element(spin, const {'rotate': 0});

  @override
  void dispose() {
    engine.dispose();
    spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const face = SizedBox.square(
      dimension: 60,
      child: ColoredBox(color: Color(0xFF222222)),
    );
    const small = SizedBox.square(
      dimension: 20,
      child: ColoredBox(color: Color(0xFF222222)),
    );
    return Directionality(
      textDirection: TextDirection.ltr,
      child: GestureDetector(
        key: const ValueKey('spin'),
        behavior: HitTestBehavior.opaque,
        onTap: () =>
            plate.run(easeTo, const EaseToParams(to: {'rotate': 180}, ms: 600)),
        child: Align(
          alignment: Alignment.topLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 80,
            children: [
              Moved(node: spin, child: face),
              if (widget.mirror)
                Moved.mirror(node: spin, child: small)
              else
                Moved(node: spin, child: small),
            ],
          ),
        ),
      ),
    );
  }
}

final _spinAndWait = SceneScript.parse('''
{"steps": [{"frame": "start"}, {"tap": {"key": "spin"}}, {"wait": 900}, {"frame": "end"}]}
''');

void main() {
  testWidgets('a mirror draws the node pose the other Moved shows', (
    tester,
  ) async {
    final clock = ManualClock(0);
    final engine = createEngine(clock: clock, writer: WidgetWriter());
    final node = GerakNode(name: 'plate');
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Moved(node: node, child: const SizedBox.square(dimension: 40)),
              const SizedBox(width: 100),
              Moved.mirror(
                node: node,
                child: const SizedBox.square(dimension: 10),
              ),
            ],
          ),
        ),
      ),
    );
    engine.element(node, const {'rotate': 90, 'opacity': 0.5});
    await tester.pump();
    expect(movedOpacity(tester, index: 1), 0.5);
    final big = movedTransform(tester);
    final small = movedTransform(tester, index: 1);
    // The same turn, each about its own middle.
    expect(small.entry(0, 1), closeTo(big.entry(0, 1), 1e-9));
    expect(small.entry(1, 0), closeTo(big.entry(1, 0), 1e-9));
    // The node's place is still the plain Moved's, not the mirror's.
    expect(place(node), const Offset(20, 20));
    engine.dispose();
    node.dispose();
  });

  testWidgets(
    'the scene check follows the node at its own Moved and skips the mirror',
    (tester) async {
      final mirrored = await checkScene(
        tester,
        () => const _Plates(),
        _spinAndWait,
      );
      expect(mirrored.clean, isTrue, reason: '$mirrored');

      // Two plain Moveds of one node are what a mirror replaces: the check sees the node jump
      // between them.
      final twice = await checkScene(
        tester,
        () => const _Plates(mirror: false),
        _spinAndWait,
      );
      expect(twice.clean, isFalse, reason: '$twice');
    },
  );
}
