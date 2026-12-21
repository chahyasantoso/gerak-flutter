import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart' show MotionInputs, MotionScene;
import 'package:gerak_flutter/gerak_flutter.dart';

final class _SpyWriter<N> extends Writer<N> {
  final List<N> left = [];

  @override
  void write(N node, Pose pose) {}

  @override
  void detach(N node, {bool keep = false}) {}

  @override
  void leaving(N node) => left.add(node);
}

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
  final label = scene.engine.derive(scene.node('label'), [
    card,
  ], (poses) => {'opacity': poses.single['opacity'] ?? 1});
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

  group('policy, smooth spring, and leaving forwarding', () {
    testWidgets('ownScene forwards calm and policy through _OwnedEngine', (
      tester,
    ) async {
      final clock = ManualClock(0);
      final engine = createEngine<Object?>(
        clock: clock,
        writer: WidgetWriter(),
        policy: MotionPolicy.reduced,
      );
      late MotionScene<Object?> captured;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: _CaptureSceneWidget(
            engine: engine,
            onScene: (scene) => captured = scene,
          ),
        ),
      );
      expect(captured.calm, isTrue);
      expect(captured.engine.policy, MotionPolicy.reduced);

      final v = captured.engine.value(0);
      final smoothed = captured.engine.smooth(
        v,
        spring: GerakMotion.standardDefaults.spatial.fast,
      );
      v.set(100);
      clock.step(16);
      expect(smoothed.current, greaterThan(0));

      captured.engine.policy = MotionPolicy.full;
      expect(captured.calm, isFalse);
      expect(engine.policy, MotionPolicy.full);

      final bounded = captured.engine.value(0, min: 0, max: 10, give: 2);
      bounded.set(20);
      expect(bounded.current, greaterThan(10));
      expect(bounded.current, lessThan(12));
      expect(bounded.current, equals(rubberBand(20, min: 0, max: 10, give: 2)));
    });

    test('composeWriters and routeWriters forward leaving', () {
      final a = _SpyWriter<Object>();
      final b = _SpyWriter<Object>();
      final composed = composeWriters<Object>([a, b]);
      const token = 'item';
      composed.leaving(token);
      expect(a.left, [token]);
      expect(b.left, [token]);

      final nodeWriter = _SpyWriter<GerakNode>();
      final strWriter = _SpyWriter<String>();
      final routed = routeWriters<GerakNode, String>(nodeWriter, strWriter);
      final node = GerakNode(name: 'n');
      routed
        ..leaving(node)
        ..leaving('s');
      expect(nodeWriter.left, [node]);
      expect(strWriter.left, ['s']);
      node.dispose();
    });
  });
}

final class _CaptureSceneWidget extends StatefulWidget {
  final Engine<Object?> engine;
  final void Function(MotionScene<Object?> scene) onScene;
  const _CaptureSceneWidget({required this.engine, required this.onScene});

  @override
  State<_CaptureSceneWidget> createState() => _CaptureSceneWidgetState();
}

final class _CaptureSceneWidgetState extends State<_CaptureSceneWidget>
    with GerakOwner<_CaptureSceneWidget> {
  @override
  void initState() {
    super.initState();
    widget.onScene(ownScene(widget.engine, (name, _) => GerakNode(name: name)));
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
