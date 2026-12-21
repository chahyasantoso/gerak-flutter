import 'package:blocks/src/domain/blocks_effect.dart';
import 'package:blocks/src/domain/layout.dart';
import 'package:blocks/src/motion/blocks_stage.dart';
import 'package:flutter_scene/scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/gerak.dart';

// Building meshes needs Flutter GPU: run with
// `flutter test --enable-impeller --enable-flutter-gpu`. Without it these tests skip.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Object? noGpu;
  setUpAll(() async {
    try {
      await Scene.initializeStaticResources();
    } catch (error) {
      noGpu = error;
    }
  });

  Future<(BlocksStage, ManualClock)> loadedStage() async {
    final clock = ManualClock();
    final stage = BlocksStage(clock: clock, initialize: () async {});
    await stage.load();
    return (stage, clock);
  }

  void settle(ManualClock clock, {double ms = 4000}) {
    for (var t = 0.0; t < ms; t += 1000 / 60) {
      clock.step(1000 / 60);
    }
  }

  void expectAt(BlocksStage stage, int i, Pose slot) {
    final pose = stage.writer.poseOf(stage.blocks[i])!;
    for (final key in ['x', 'y', 'z', 'scale']) {
      expect(pose[key], closeTo(slot[key]!, 1e-3), reason: 'block $i $key');
    }
    expect(pose['opacity'], closeTo(1, 1e-3), reason: 'block $i opacity');
  }

  test('load builds six blocks on the turntable', () async {
    if (noGpu != null) return markTestSkipped('needs Flutter GPU: $noGpu');
    final (stage, _) = await loadedStage();
    expect(stage.blocks, hasLength(6));
    expect(stage.turntable.children, stage.blocks);
    expect(stage.loaded, isTrue);
  });

  test(
    'the blocks fall in, one after another, and settle in the ring',
    () async {
      if (noGpu != null) return markTestSkipped('needs Flutter GPU: $noGpu');
      final (stage, clock) = await loadedStage();
      stage.play(const Enter(Layout.ring));
      clock.step(1000 / 60);
      final first = stage.writer.poseOf(stage.blocks[0])!;
      final last = stage.writer.poseOf(stage.blocks[5])!;
      expect(first['y'], greaterThan(0));
      expect(
        last['y'],
        closeTo(fallFrom['y']!, 1e-6),
        reason: 'the last block waits its turn',
      );
      expect(last['opacity'], 0);
      settle(clock);
      for (var i = 0; i < 6; i++) {
        expectAt(stage, i, slotOf(Layout.ring, i, 6));
      }
      expect(stage.blocks.every((b) => b.visible), isTrue);
    },
  );

  test(
    'rearranging springs every block to the new layout, keeping the pick',
    () async {
      if (noGpu != null) return markTestSkipped('needs Flutter GPU: $noGpu');
      final (stage, clock) = await loadedStage();
      stage.play(const Enter(Layout.ring));
      settle(clock);
      stage.play(const Pick(Layout.ring, picked: 2));
      settle(clock);
      expectAt(stage, 2, pickedSlotOf(Layout.ring, 2, 6));
      stage.play(const Rearrange(Layout.tower, picked: 2));
      settle(clock);
      for (var i = 0; i < 6; i++) {
        expectAt(
          stage,
          i,
          i == 2
              ? pickedSlotOf(Layout.tower, i, 6)
              : slotOf(Layout.tower, i, 6),
        );
      }
    },
  );

  test(
    'a pick spins the block in its own lane and settles back to its slot turn',
    () async {
      if (noGpu != null) return markTestSkipped('needs Flutter GPU: $noGpu');
      final (stage, clock) = await loadedStage();
      stage.play(const Enter(Layout.wave));
      settle(clock);
      stage.play(const Pick(Layout.wave, picked: 4));
      settle(clock, ms: 200);
      final spinning = stage.writer.poseOf(stage.blocks[4])!['rotateY']!;
      // The pick kicks its spin the negative way about y.
      expect(spinning, lessThan(-30));
      settle(clock, ms: 5000);
      expect(stage.writer.poseOf(stage.blocks[4])!['rotateY'], closeTo(0, 0.5));
      stage.play(const Pick(Layout.wave, dropped: 4));
      settle(clock);
      expectAt(stage, 4, slotOf(Layout.wave, 4, 6));
    },
  );

  test(
    'effects before load are ignored, and dispose takes the blocks out',
    () async {
      if (noGpu != null) return markTestSkipped('needs Flutter GPU: $noGpu');
      final clock = ManualClock();
      final stage = BlocksStage(clock: clock, initialize: () async {});
      stage.play(const Enter(Layout.ring));
      expect(clock.pending(), isFalse);
      await stage.load();
      stage.play(const Enter(Layout.ring));
      settle(clock, ms: 500);
      stage.dispose();
      settle(clock, ms: 100);
      expect(stage.turntable.children, isEmpty);
      expect(clock.pending(), isFalse);
    },
  );
}
