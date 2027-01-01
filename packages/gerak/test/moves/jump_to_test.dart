import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

void main() {
  group('jumpTo', () {
    test('nothing changes before at, and at at it is there in one step', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      final engine = createEngine<String>(clock: clock, writer: writer);
      final box = engine.element('box', const {'x': 0, 'opacity': 1});

      final run = box.run(jumpTo, const {'x': 120.0}, at: 200);

      clock.step(100);
      expect(writer.poseAt('box', clock.now())?['x'], closeTo(0, 1e-6));

      clock.step(100);
      expect(writer.poseAt('box', clock.now())?['x'], closeTo(120, 1e-6));
      expect(run.lands, closeTo(200, 1e-6));
      expect(run.settles, closeTo(200, 1e-6));
    });

    test('other keys go on', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      final engine = createEngine<String>(clock: clock, writer: writer);
      final box = engine.element('box', const {'x': 0, 'y': 0});

      box.easeTo(const {'y': 100}, ms: 400, ease: Eases.linear);
      box.run(jumpTo, const {'x': 50.0}, at: 200);

      clock.step(200);
      expect(writer.poseAt('box', clock.now())?['x'], closeTo(50, 1e-6));
      expect(writer.poseAt('box', clock.now())?['y'], closeTo(50, 1e-6));

      clock.step(200);
      expect(writer.poseAt('box', clock.now())?['x'], closeTo(50, 1e-6));
      expect(writer.poseAt('box', clock.now())?['y'], closeTo(100, 1e-6));
    });

    test('engine sleeps afterwards', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      final engine = createEngine<String>(clock: clock, writer: writer);
      final box = engine.element('box', const {'x': 0});

      box.run(jumpTo, const {'x': 80.0}, at: 100);
      clock.step(100);
      expect(writer.poseAt('box', clock.now())?['x'], closeTo(80, 1e-6));

      clock.step(16);
      expect(clock.pending(), isFalse);
    });

    test('a later run starts from it', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      final engine = createEngine<String>(clock: clock, writer: writer);
      final box = engine.element('box', const {'x': 0});

      box.run(jumpTo, const {'x': 100.0}, at: 100);
      clock.step(100);
      expect(writer.poseAt('box', clock.now())?['x'], closeTo(100, 1e-6));

      box.easeTo(const {'x': 200}, ms: 200, ease: Eases.linear);
      clock.step(100);
      expect(writer.poseAt('box', clock.now())?['x'], closeTo(150, 1e-6));

      clock.step(100);
      expect(writer.poseAt('box', clock.now())?['x'], closeTo(200, 1e-6));
    });
  });
}
