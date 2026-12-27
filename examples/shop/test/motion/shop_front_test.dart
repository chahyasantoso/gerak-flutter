import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/gerak.dart';
import 'package:gerak/tools.dart' show motionScene;
import 'package:shop/src/domain/catalogue.dart';
import 'package:shop/src/motion/shelf_layout.dart';
import 'package:shop/src/motion/shop_front.dart';

void main() {
  test('a toy the filter hides goes into the shelf, not out under it, and stays gone', () {
    final clock = ManualClock();
    final writer = CollectingWriter<String>(clock);
    final engine = createEngine(clock: clock, writer: writer);
    final front = shopFrontWith<String>(motionScene(engine, (name, _) => name));
    void runFor(double ms) {
      final end = clock.now() + ms;
      while (clock.now() < end) {
        clock.step(1000 / 60);
      }
    }

    front['open']!();
    runFor(4000);
    final from = writer.writes.length;
    front['filter']!(ToyCategory.windUps.index.toDouble(), 0.0);
    runFor(3000);

    final hidden = catalogue.where(
      (toy) => toy.category != ToyCategory.windUps,
    );
    expect(hidden, isNotEmpty);
    for (final toy in hidden) {
      final poses = [
        for (final write in writer.writes.skip(from))
          if (write.node == 'toy ${toy.id}') write.pose,
      ];
      final gone = poses.indexWhere((pose) => pose['visible']! <= 0);
      expect(gone, greaterThan(0), reason: toy.id);
      for (final (i, pose) in poses.indexed) {
        expect(pose['y'], greaterThan(standBase), reason: toy.id);
        expect(
          pose['visible']! <= 0,
          i >= gone,
          reason: '${toy.id} shows again at write $i',
        );
      }
    }
  });
}
