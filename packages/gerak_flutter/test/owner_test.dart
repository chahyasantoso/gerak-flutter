import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;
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

MotionInputs _cardMotion<N>(MotionScene<N> scene) {
  final card = scene.engine.element(scene.node('card'), const {'opacity': 1});
  final label = scene.engine.derive(
    scene.node('label'),
    [card],
    (poses) => {'opacity': poses.single['opacity'] ?? 1},
  );
  return {
    'fade': () {
      card.run(easeTo, const EaseToParams(to: {'opacity': 0.5}, ms: 200));
      label.runs();
    },
  };
}

final class _SceneWidget extends StatefulWidget {
  final Engine<Object?> engine;
  final void Function(GerakNode card, GerakNode label) onBuilt;
  const _SceneWidget({required this.engine, required this.onBuilt});

  @override
  State<_SceneWidget> createState() => _SceneWidgetState();
}

final class _SceneWidgetState extends State<_SceneWidget>
    with GerakOwner<_SceneWidget> {
  late final _card = ownNode(name: 'card');
  late final _label = ownNode(name: 'label');
  late final MotionInputs _inputs;

  @override
  void initState() {
    super.initState();
    _inputs = _cardMotion<Object?>(
      ownScene(
        widget.engine,
        (name, _) => switch (name) {
          'card' => _card,
          'label' => _label,
          _ => throw ArgumentError(name),
        },
      ),
    );
    (_inputs['fade']! as void Function())();
    widget.onBuilt(_card, _label);
  }

  @override
  Widget build(BuildContext context) => Stack(
    textDirection: TextDirection.ltr,
    children: [
      Moved(node: _card, child: const SizedBox(width: 10, height: 10)),
      Moved(node: _label, child: const SizedBox(width: 10, height: 10)),
    ],
  );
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

  testWidgets('ownScene removes elements and disposes ownNodes on dispose', (
    tester,
  ) async {
    final clock = ManualClock(0);
    final engine = createEngine<Object?>(clock: clock, writer: WidgetWriter());
    late GerakNode card;
    late GerakNode label;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: _SceneWidget(
          engine: engine,
          onBuilt: (c, l) {
            card = c;
            label = l;
          },
        ),
      ),
    );
    expect(card.state, NodeState.placed);
    expect(label.state, NodeState.placed);
    await tester.pumpWidget(const SizedBox());
    clock.step(16);
    expect(card.state, NodeState.removed);
    expect(label.state, NodeState.removed);
    expect(() => card.addListener(() {}), throwsFlutterError);
    expect(() => label.addListener(() {}), throwsFlutterError);
  });
}
