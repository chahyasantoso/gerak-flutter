import 'package:flutter/foundation.dart';
import 'package:flutter_scene/scene.dart';
import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_scene/gerak_scene.dart';
import 'package:vector_math/vector_math.dart' as vm;

import '../domain/blocks_effect.dart';
import '../domain/layout.dart';
import 'blocks_motion.dart';
import 'palette3d.dart';

/// Where the blocks start before they fall in, on top of their first slot.
const Pose fallFrom = {'y': 5, 'opacity': 0, 'rotateY': 180};

/// The gerak side of the demo: a flutter_scene [Scene] with a turntable that sways and six blocks
/// on it, each a gerak element whose poses a [SceneWriter] puts on its node.
final class BlocksStage extends ChangeNotifier implements BlocksMotion {
  final int count;
  final Clock clock;
  final Scene scene;
  final SceneWriter writer = SceneWriter();
  late final Engine<Node> engine;
  final Node turntable = Node(name: 'turntable');
  final List<Node> blocks = [];
  final List<Element<Node>> _elements = [];
  Element<Node>? _turn;
  final Future<void> Function() _initialize;
  bool _loaded = false;

  /// [initialize] readies the 3D engine; flutter_scene's own by default.
  BlocksStage({
    required this.clock,
    this.count = 6,
    Scene? scene,
    Future<void> Function()? initialize,
  }) : scene = scene ?? Scene(),
       _initialize = initialize ?? Scene.initializeStaticResources {
    engine = createEngine(clock: clock, writer: writer);
  }

  bool get loaded => _loaded;

  /// The gerak elements of the blocks, in order; empty until [load] completes.
  List<Element<Node>> get elements => List.unmodifiable(_elements);

  @override
  Future<void> load() async {
    if (_loaded) return;
    await _initialize();
    for (var i = 0; i < count; i++) {
      final material = PhysicallyBasedMaterial()
        ..baseColorFactor = Palette3d.block(i)
        ..roughnessFactor = 0.45
        ..metallicFactor = 0.05;
      final block = Node(
        name: 'block $i',
        mesh: Mesh(CuboidGeometry(vm.Vector3(1, 0.6, 1)), material),
      );
      blocks.add(block);
      turntable.add(block);
    }
    scene.add(turntable);
    _loaded = true;
    notifyListeners();
  }

  @override
  void play(BlocksEffect effect) {
    if (!_loaded) return;
    switch (effect) {
      case Unchanged():
        return;
      case Enter(:final layout):
        _enter(layout);
      case Rearrange(:final layout, :final picked):
        for (var i = 0; i < count; i++) {
          _springTo(
            i,
            i == picked
                ? pickedSlotOf(layout, i, count)
                : slotOf(layout, i, count),
            delay: stagger(i, count, each: 45),
          );
        }
      case Pick(:final layout, :final picked, :final dropped):
        if (dropped != null) _springTo(dropped, slotOf(layout, dropped, count));
        if (picked != null) {
          _springTo(picked, pickedSlotOf(layout, picked, count));
          _elements[picked].run(
            kick,
            const KickParams(
              speed: {'rotateY': -900},
              stiffness: 60,
              damping: 9,
            ),
            lane: 'spin',
          );
        }
    }
  }

  void _enter(Layout layout) {
    final turn = _turn = engine.element(turntable, const {'rotateY': 0});
    turn.run(oscillate, const OscillateParams(by: {'rotateY': -25}, ms: 9000));
    for (var i = 0; i < count; i++) {
      final slot = slotOf(layout, i, count);
      final element = engine.element(blocks[i], {
        ...slot,
        'y': slot['y']! + fallFrom['y']!,
        'rotateY': slot['rotateY']! + fallFrom['rotateY']!,
        'opacity': fallFrom['opacity']!,
      });
      element.lane('spin', mode: LaneMode.add, order: 1);
      _elements.add(element);
      _springTo(i, slot, delay: stagger(i, count, each: 110));
    }
  }

  void _springTo(int index, Pose to, {double delay = 0}) {
    final element = _elements[index];
    element.run(
      springTo,
      SpringToParams(to: {...to, 'opacity': 1}, stiffness: 140, damping: 16),
      at: clock.now() + delay,
    );
  }

  /// Takes every element out, so the engine stops asking for frames.
  @override
  void dispose() {
    for (final element in _elements) {
      element.remove();
    }
    _turn?.remove();
    super.dispose();
  }
}
