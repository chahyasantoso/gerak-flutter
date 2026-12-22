import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

final class _EventLogWriter extends Writer<String> {
  final Clock clock;
  final List<String> events = [];
  bool _disposed = false;

  _EventLogWriter(this.clock);

  @override
  bool get disposed => _disposed;

  @override
  void write(String node, Pose pose) {
    if (_disposed) throw StateError('write after dispose');
    events.add('write:$node@${clock.now().round()}');
  }

  @override
  void leaving(String node) {
    if (_disposed) throw StateError('leaving after dispose');
    events.add('leaving:$node@${clock.now().round()}');
  }

  @override
  void detach(String node, {bool keep = false}) {
    if (_disposed) throw StateError('detach after dispose');
    events.add('detach:$node@${clock.now().round()}');
  }

  @override
  void dispose() {
    _disposed = true;
    events.add('dispose@${clock.now().round()}');
  }
}

final class _NoOpWriter extends Writer<String> {
  @override
  void write(String node, Pose pose) {}

  @override
  void detach(String node, {bool keep = false}) {}
}

void main() {
  group(Writer, () {
    group('leaving', () {
      late ManualClock clock;
      late _EventLogWriter writer;
      late Engine<String> engine;

      setUp(() {
        clock = ManualClock(0);
        writer = _EventLogWriter(clock);
        engine = createEngine(clock: clock, writer: writer);
      });

      test('has a safe default no-op implementation on $Writer subclasses', () {
        final plainWriter = _NoOpWriter();
        final plainEngine = createEngine(clock: clock, writer: plainWriter);
        final item = plainEngine.element('row', const {'opacity': 1});

        expect(
          () => item.removeWith(
            easeTo,
            const EaseToParams(to: {'opacity': 0}, ms: 100),
          ),
          returnsNormally,
        );
        expect(() => clock.to(150), returnsNormally);
      });

      test(
        'fires once immediately when removeWith is called without future at',
        () {
          final item = engine.element('row', const {'opacity': 1});
          clock.to(20);
          writer.events.clear();

          item.removeWith(
            easeTo,
            const EaseToParams(to: {'opacity': 0}, ms: 100),
          );
          // Duplicate removeWith while already leaving is ignored.
          item.removeWith(
            easeTo,
            const EaseToParams(to: {'opacity': 0}, ms: 50),
          );

          expect(writer.events, equals(['leaving:row@20']));

          clock.to(60);
          clock.to(140);

          expect(
            writer.events.where((e) => e.startsWith('leaving:')),
            equals(['leaving:row@20']),
          );
          expect(writer.events.last, equals('detach:row@140'));
        },
      );

      test('treats a past at on removeWith as immediate and fires once', () {
        final item = engine.element('row', const {'opacity': 1});
        clock.to(50);
        writer.events.clear();

        item.removeWith(
          easeTo,
          const EaseToParams(to: {'opacity': 0}, ms: 60),
          at: 10,
        );

        expect(writer.events, equals(['leaving:row@50']));
        clock.to(130);
        expect(
          writer.events.where((e) => e.startsWith('leaving:')),
          hasLength(1),
        );
      });

      test('defers leaving until future at arrives and fires before exit writes and detach', () {
        final item = engine.element('row', const {'opacity': 1});
        clock.to(16);
        writer.events.clear();

        item.removeWith(
          easeTo,
          const EaseToParams(to: {'opacity': 0}, ms: 100),
          at: 200,
        );

        clock.to(100);
        clock.to(199);
        expect(writer.events.where((e) => e.startsWith('leaving:')), isEmpty);

        clock.to(200);
        clock.to(250);
        clock.to(320);

        final leavingEvents = writer.events
            .where((e) => e.startsWith('leaving:'))
            .toList();
        expect(leavingEvents, equals(['leaving:row@200']));
        expect(
          writer.events.indexOf('leaving:row@200'),
          lessThan(writer.events.indexOf('detach:row@320')),
        );
      });

      test('never fires on plain remove, timed remove, or unstarted exit cut short by remove(now: true)', () {
        final immediate = engine.element('a', const {'x': 0});
        final timed = engine.element('b', const {'x': 0});
        final cutShort = engine.element('c', const {'opacity': 1});

        immediate.remove();
        timed.remove(at: 100);
        cutShort.removeWith(
          easeTo,
          const EaseToParams(to: {'opacity': 0}, ms: 100),
          at: 200,
        );

        clock.to(50);
        cutShort.remove(now: true);
        clock.to(120);
        clock.to(250);

        expect(writer.events.where((e) => e.startsWith('leaving:')), isEmpty);
        expect(
          writer.events.where((e) => e.startsWith('detach:')),
          hasLength(3),
        );
      });

      test('never fires after engine.dispose, after writer.dispose, or when exit throws at t = 0', () {
        final beforeEngineDispose = engine.element('a', const {'opacity': 1});
        final scheduledBeforeDispose = engine.element('b', const {
          'opacity': 1,
        });
        final throwingEl = engine.element('bad', const {'opacity': 1});

        final badExit = Move<Null>(
          (_, _, _, _) => throw ArgumentError('broken exit'),
        );
        expect(() => throwingEl.removeWith(badExit, null), throwsArgumentError);
        expect(writer.events.where((e) => e.startsWith('leaving:')), isEmpty);

        scheduledBeforeDispose.removeWith(
          easeTo,
          const EaseToParams(to: {'opacity': 0}, ms: 100),
          at: 200,
        );
        engine.dispose();

        expect(
          () => beforeEngineDispose.removeWith(
            easeTo,
            const EaseToParams(to: {'opacity': 0}, ms: 100),
          ),
          returnsNormally,
        );
        clock.to(250);
        expect(writer.events.where((e) => e.startsWith('leaving:')), isEmpty);

        final writer2 = _EventLogWriter(clock);
        final engine2 = createEngine(clock: clock, writer: writer2);
        final afterWriterDispose = engine2.element('c', const {'opacity': 1});
        writer2.dispose();

        expect(
          () => afterWriterDispose.removeWith(
            easeTo,
            const EaseToParams(to: {'opacity': 0}, ms: 100),
          ),
          returnsNormally,
        );
        expect(writer2.events.where((e) => e.startsWith('leaving:')), isEmpty);
      });
    });
  });

  group(CollectingWriter, () {
    test(
      'records $Leaving entries in order and forwards through $Timeline',
      () {
        final clock = ManualClock(0);
        final writer = CollectingWriter<String>(clock);
        final engine = createEngine(clock: clock, writer: writer);

        final first = engine.element('first', const {'opacity': 1});
        final second = engine.element('second', const {'opacity': 1});

        clock.to(30);
        first.removeWith(
          easeTo,
          const EaseToParams(to: {'opacity': 0}, ms: 80),
        );
        second.removeWith(
          easeTo,
          const EaseToParams(to: {'opacity': 0}, ms: 80),
          at: 120,
        );
        clock.to(150);

        expect([
          for (final Leaving(:time, :node) in writer.leavings) (time, node),
        ], equals([(30.0, 'first'), (150.0, 'second')]));

        final timelineClock = ManualClock(0);
        final timelineWriter = CollectingWriter<String>(timelineClock);
        final timeline = createTimeline<String>(
          clock: timelineClock,
          writer: timelineWriter,
          ms: 400,
          build: (sceneEngine) {
            sceneEngine
                .element('banner', const {'opacity': 1})
                .removeWith(
                  easeTo,
                  const EaseToParams(to: {'opacity': 0}, ms: 100),
                  at: 150,
                );
          },
        );

        expect(timelineWriter.leavings, isEmpty);
        timeline.seek(200);
        expect([
          for (final entry in timelineWriter.leavings) (entry.time, entry.node),
        ], equals([(0.0, 'banner')]));
        timeline.dispose();
      },
    );
  });
}
