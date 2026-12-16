import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

final class _Box extends StatefulWidget {
  final Engine<Object?> engine;
  final void Function(GerakElement<Object?> element) onOwned;
  final bool exit;
  const _Box({required this.engine, required this.onOwned, this.exit = false});

  @override
  State<_Box> createState() => _BoxState();
}

final class _BoxState extends State<_Box> with GerakOwner<_Box> {
  late final GerakElement<Object?> _box = own(
    widget.engine,
    const {'x': 0, 'opacity': 1},
    name: 'box',
    leave: widget.exit
        ? (e) => e.removeWith(
            easeTo,
            const EaseToParams(to: {'opacity': 0}, ms: 200),
          )
        : null,
  );

  @override
  void initState() {
    super.initState();
    widget.onOwned(_box);
  }

  @override
  Widget build(BuildContext context) =>
      Moved(node: _box.gerakNode, child: const SizedBox(width: 10, height: 10));
}

void main() {
  testWidgets(
    'an owned element goes with its widget, and its node is disposed',
    (tester) async {
      final clock = ManualClock(0);
      final engine = createEngine<Object?>(
        clock: clock,
        writer: WidgetWriter(),
      );
      late GerakElement<Object?> box;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: _Box(engine: engine, onOwned: (e) => box = e),
        ),
      );
      final node = box.gerakNode;
      expect(node.pose['opacity'], 1);
      await tester.pumpWidget(const SizedBox());
      clock.step(16);
      expect(node.state, NodeState.removed);
      expect(() => node.addListener(() {}), throwsFlutterError);
    },
  );

  testWidgets('an owned node with an exit is disposed after the exit plays', (
    tester,
  ) async {
    final clock = ManualClock(0);
    final engine = createEngine<Object?>(clock: clock, writer: WidgetWriter());
    late GerakElement<Object?> box;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: _Box(engine: engine, onOwned: (e) => box = e, exit: true),
      ),
    );
    final node = box.gerakNode;
    await tester.pumpWidget(const SizedBox());
    clock.step(100);
    expect(node.state, isNot(NodeState.removed));
    expect(node.pose['opacity'], lessThan(1));
    clock.step(200);
    expect(node.state, NodeState.removed);
  });
}
