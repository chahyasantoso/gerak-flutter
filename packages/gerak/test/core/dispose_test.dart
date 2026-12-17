import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

/// Records writes, and throws on a write after dispose, as Flutter's writers do.
final class _StrictWriter extends Writer<String> {
  final List<String> log = [];
  bool _disposed = false;

  @override
  bool get disposed => _disposed;

  @override
  void write(String node, Pose pose) {
    if (_disposed) throw StateError('gerak: write after dispose');
    log.add('write:$node');
  }

  @override
  void detach(String node, {bool keep = false}) {
    if (_disposed) throw StateError('gerak: detach after dispose');
    log.add('detach:$node');
  }

  @override
  void dispose() {
    _disposed = true;
    log.add('dispose');
  }
}

void main() {
  group('an engine closing mid-motion', () {
    test('dispose stops it drawing and disposes its writer once', () {
      final clock = ManualClock(0);
      final writer = _StrictWriter();
      final engine = createEngine(clock: clock, writer: writer);
      final dot = engine.element('dot', const {'x': 0});
      dot.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 500));
      clock.step(16);
      final before = writer.log.length;

      engine
        ..dispose()
        ..dispose();
      expect(engine.disposed, isTrue);
      expect(writer.log.where((e) => e == 'dispose'), hasLength(1));

      // The tick asked for before closing, and every later change, write nothing.
      clock.step(16);
      dot.run(easeTo, const EaseToParams(to: {'x': 0}, ms: 300));
      dot.remove();
      engine.draw();
      clock.step(16);
      expect(writer.log, hasLength(before + 1));
      expect(
        () => engine.element('late', const {'x': 0}),
        throwsA(isA<StateError>()),
      );
    });

    test('a writer disposed first stops the engine instead of throwing', () {
      final clock = ManualClock(0);
      final writer = _StrictWriter();
      final engine = createEngine(clock: clock, writer: writer);
      engine
          .element('dot', const {'x': 0})
          .run(easeTo, const EaseToParams(to: {'x': 100}, ms: 500));
      clock.step(16);

      writer.dispose();
      expect(() => clock.step(16), returnsNormally);
      expect(engine.disposed, isTrue);
      expect(writer.log.last, 'dispose');
    });
  });
}
