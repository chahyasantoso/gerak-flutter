import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_scene/gerak_scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

const _floats = BillboardGeometry.floatsPerInstance;

/// What [writer] lays out for each sprite that shows, as flutter_scene's batch takes it.
List<Float32List> _laidOut(SceneSpriteWriter<Object> writer) {
  final data = Float32List(writer.written.length * _floats);
  final count = writer.fill(data);
  return [
    for (var i = 0; i < count; i++)
      Float32List.sublistView(data, i * _floats, (i + 1) * _floats),
  ];
}

Matcher _floatsNear(List<double> values) =>
    pairwiseCompare<double, double>(values, (a, b) => (a - b).abs() < 1e-5, '');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('lays a pose out: place, size, turn, opacity and cell', () {
    final writer =
        SceneSpriteWriter<String>(
            columns: 3,
            rows: 2,
            cell: (node, pose) => node == 'b' ? 4 : 1,
            size: (_) => 0.5,
          )
          ..write('a', const {'x': 1, 'y': 2, 'z': 3})
          ..write('b', const {
            'scale': 2,
            'scaleX': 3,
            'rotate': 90,
            'opacity': 0.25,
          });
    addTearDown(writer.dispose);
    final [a, b] = _laidOut(writer);
    expect(a, _floatsNear([1, 2, 3, 0.5, 0.5, 0, 1, 1, 1, 1, 1, 0, 0, 0]));
    expect(
      b,
      _floatsNear([0, 0, 0, 3, 1, math.pi / 2, 1, 1, 1, 0.25, 4, 0, 0, 0]),
    );
  });

  test('leaves out what does not show, and takes a bad number as none', () {
    final writer = SceneSpriteWriter<String>()
      ..write('gone', const {'opacity': 0})
      ..write('bad', const {'x': double.nan, 'opacity': 7});
    addTearDown(writer.dispose);
    final [bad] = _laidOut(writer);
    expect(bad[0], 0);
    expect(bad[9], 1);
  });

  test('asks once where a node counts from, as it first shows', () {
    vm.Vector3? place;
    var asked = 0;
    final writer = SceneSpriteWriter<String>(
      from: (_) {
        asked += 1;
        return place;
      },
    )..write('a', const {'x': 1, 'opacity': 0});
    addTearDown(writer.dispose);
    expect(_laidOut(writer), isEmpty);
    expect(asked, 0, reason: 'not while it is unseen');

    writer.write('a', const {'x': 1});
    expect(_laidOut(writer), isEmpty, reason: 'it has no place yet');

    place = vm.Vector3(10, 20, 30);
    expect(_laidOut(writer).single.take(3), [11, 20, 30]);
    place.x = 99;
    writer.write('a', const {'x': 2});
    expect(_laidOut(writer).single.take(3), [12, 20, 30]);
    expect(asked, 2);

    // Kept, it goes on from the same place; let go of, it is asked anew.
    writer
      ..detach('a', keep: true)
      ..write('a', const {'x': 0});
    expect(_laidOut(writer).single.first, 10);
    writer
      ..detach('a')
      ..write('a', const {'x': 0});
    expect(_laidOut(writer).single.first, 99);
  });

  test('tells its listeners of a change once a flush, and holds still', () {
    final writer = SceneSpriteWriter<String>();
    addTearDown(writer.dispose);
    var told = 0;
    writer
      ..addListener(() => told += 1)
      ..write('a', const {'x': 1})
      ..write('b', const {'x': 1})
      ..flush();
    expect(told, 1);
    writer
      ..write('a', const {'x': 1})
      ..flush();
    expect(told, 1, reason: 'nothing changed');
    writer
      ..detach('b')
      ..flush();
    expect(told, 2);
    expect(writer.written, ['a']);
  });

  test('an engine throws sprites with it, and they go', () {
    final clock = ManualClock();
    final writer = SceneSpriteWriter<String>();
    final engine = createEngine<String>(clock: clock, writer: writer);
    addTearDown(writer.dispose);
    engine
        .element('spark', const {'x': 0, 'y': 0})
        .removeWith(easeTo, const EaseToParams(to: {'y': 2}, ms: 100));
    clock.step(50);
    expect(_laidOut(writer).single[1], inExclusiveRange(0, 2));
    clock
      ..step(60)
      ..step(60);
    expect(writer.written, isEmpty);
  });

  test('takes its node out of the scene when disposed', () {
    final root = Node();
    final writer = SceneSpriteWriter<String>();
    root.add(writer.node);
    writer.dispose();
    expect(root.children, isEmpty);
    expect(writer.disposed, isTrue);
    expect(() => writer.write('a', const {}), throwsStateError);
  });

  test('has nothing to warm up with before its texture is set', () {
    final writer = SceneSpriteWriter<String>();
    addTearDown(writer.dispose);
    expect(writer.warmUpNode, throwsStateError);
  });

  // Needs Flutter GPU: run with `--enable-impeller --enable-flutter-gpu`. Without it, it skips.
  test('has a sprite to warm up with while none shows', () async {
    try {
      await Scene.initializeStaticResources();
    } catch (missing) {
      return markTestSkipped('needs Flutter GPU: $missing');
    }
    final writer = SceneSpriteWriter<String>()
      ..texture = Texture2D.fromPixels(
        Uint8List.fromList([255, 255, 255, 255]),
        1,
        1,
      );
    addTearDown(writer.dispose);
    (int, Material) drawn(Node node) {
      final MeshPrimitive(:geometry, :material) = node.mesh!.primitives.single;
      return ((geometry as BillboardGeometry).instanceCount, material);
    }

    // The engine builds a pipeline at its first draw, and a batch of none draws nothing.
    final (none, material) = drawn(writer.node);
    expect(none, 0);
    final (one, warmed) = drawn(writer.warmUpNode());
    expect(one, 1);
    expect(warmed, same(material), reason: 'it warms what the sprites use');
  });
}
