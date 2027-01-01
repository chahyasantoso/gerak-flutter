import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

/// A node for the timeline tests: compared by identity, labelled by its id, else its name.
final class TNode {
  final String? id;
  final String? name;
  TNode({this.id, this.name});

  @override
  String toString() => 'TNode(${id ?? name})';
}

/// The label TS's timeline reads from a node: a non-empty id, else a non-empty name, else "node".
String nodeLabel(TNode node) {
  final id = node.id;
  if (id != null && id.isNotEmpty) return id;
  final name = node.name;
  if (name != null && name.isNotEmpty) return name;
  return 'node';
}

/// A writer whose every call is a function, like a TS object literal writer.
final class FnWriter<N> extends Writer<N> {
  final void Function(N node, Pose pose) onWrite;
  final void Function(N node, bool keep) onDetach;
  final void Function(N node)? onCut;
  final void Function()? onFlush;
  final void Function()? onDispose;

  FnWriter({
    required this.onWrite,
    required this.onDetach,
    this.onCut,
    this.onFlush,
    this.onDispose,
  });

  @override
  void write(N node, Pose pose) => onWrite(node, pose);

  @override
  void detach(N node, {bool keep = false}) => onDetach(node, keep);

  @override
  void cut(N node) => onCut?.call(node);

  @override
  void flush() => onFlush?.call();

  @override
  void dispose() => onDispose?.call();
}

/// A page clock that counts its schedules and passes them to [base].
final class CountingClock implements Clock {
  final ManualClock base;
  int scheduledCount = 0;
  CountingClock(this.base);

  @override
  double now() => base.now();

  @override
  void schedule(void Function() tick) {
    scheduledCount += 1;
    base.schedule(tick);
  }
}

Matcher throwsWithMessage(String text) =>
    throwsA(predicate((Object? e) => e.toString().contains(text)));

int countOf(List<String> log, String entry) =>
    log.where((e) => e == entry).length;

final leaderNode = TNode(name: 'leader');
final followerNode = TNode(name: 'follower');
const double sceneMs = 1000;
const double target = 600;

void buildScene(Engine<TNode> engine) {
  final leader = engine.element(leaderNode, const {
    'x': 0,
    'y': 0,
    'opacity': 1,
  });
  final follower = engine.element(followerNode, const {
    'x': 0,
    'y': 0,
    'opacity': 1,
  });
  leader.lane('hover', mode: LaneMode.replace, order: 2);
  leader.lane('wobble', mode: LaneMode.add, order: 3);

  leader.run(springTo, const SpringToParams(to: {'x': 180}));
  leader.run(easeTo, const EaseToParams(to: {'y': 90}, ms: 400), at: 150);
  leader.run(
    easeTo,
    const EaseToParams(to: {'opacity': 0.4}, ms: 100),
    lane: 'hover',
    at: 100,
  );
  leader.release('hover', ms: 200, at: 350);
  leader.run(
    oscillate,
    const OscillateParams(by: {'y': 12}, ms: 250),
    lane: 'wobble',
  );
  follower.run(
    follow,
    FollowParams(target: leader, offset: const {'x': 20, 'y': -10}, ms: 180),
  );
}

({Pose? leader, Pose? follower}) lastPoses(CollectingWriter<TNode> writer) => (
  leader: writer.poseAt(leaderNode, double.infinity),
  follower: writer.poseAt(followerNode, double.infinity),
);

({Pose? leader, Pose? follower}) playAtFps(
  double fps,
  double until, {
  bool loop = false,
}) {
  final clock = ManualClock(0);
  final writer = CollectingWriter<TNode>(clock);
  final timeline = createTimeline<TNode>(
    clock: clock,
    writer: writer,
    ms: sceneMs,
    loop: loop,
    build: buildScene,
    label: nodeLabel,
  );
  timeline.play();
  final steps = ((until * fps) / 1000).round();
  for (var i = 1; i <= steps; i += 1) {
    clock.to((i * 1000) / fps);
  }
  return lastPoses(writer);
}

void expectSamePoses(
  ({Pose? leader, Pose? follower}) actual,
  ({Pose? leader, Pose? follower}) expected,
) {
  expect(actual.leader, equals(expected.leader));
  expect(actual.follower, equals(expected.follower));
}

/// One kept place per node, as a DOM writer keeps one: a placeholder stands in the parent list.
final class PlaceItem {
  final String name;
  final bool placeholder;
  PlaceItem(this.name, {this.placeholder = false});

  @override
  String toString() => 'PlaceItem($name)';
}

final class PlaceWriter {
  final List<PlaceItem> parent;
  final Map<PlaceItem, PlaceItem> places = {};
  final Map<PlaceItem, Pose> lastPoses = {};
  final List<({PlaceItem node, bool keep})> detaches = [];
  bool _disposed = false;
  late final Writer<PlaceItem> writer;

  PlaceWriter(this.parent) {
    writer = FnWriter<PlaceItem>(
      onWrite: (node, pose) {
        final placeholder = places[node];
        if (placeholder != null) {
          places.remove(node);
          final idx = parent.indexOf(placeholder);
          if (idx != -1) parent[idx] = node;
        }
        lastPoses[node] = Pose.of(pose);
      },
      onDetach: (node, keep) {
        detaches.add((node: node, keep: keep));
        if (keep) {
          if (places.containsKey(node)) return;
          final idx = parent.indexOf(node);
          if (idx != -1) {
            final placeholder = PlaceItem(
              'placeholder:${node.name}',
              placeholder: true,
            );
            parent[idx] = placeholder;
            places[node] = placeholder;
          }
          return;
        }
        final placeholder = places[node];
        if (placeholder != null) {
          places.remove(node);
          final idx = parent.indexOf(placeholder);
          if (idx != -1) parent.removeAt(idx);
        } else {
          final idx = parent.indexOf(node);
          if (idx != -1) parent.removeAt(idx);
        }
      },
      onDispose: () {
        _disposed = true;
      },
    );
  }

  bool wasDisposed() => _disposed;
}

void main() {
  group('E28: createTimeline', () {
    test('shows the same pose on every node at T across 60 fps, 30 fps, direct seek, seek back, and k loops', () {
      final at60 = playAtFps(60, target);
      final at30 = playAtFps(30, target);

      final directClock = ManualClock(0);
      final directWriter = CollectingWriter<TNode>(directClock);
      final direct = createTimeline<TNode>(
        clock: directClock,
        writer: directWriter,
        ms: sceneMs,
        build: buildScene,
        label: nodeLabel,
      );
      direct.seek(target);
      final atDirect = lastPoses(directWriter);

      final backClock = ManualClock(0);
      final backWriter = CollectingWriter<TNode>(backClock);
      final back = createTimeline<TNode>(
        clock: backClock,
        writer: backWriter,
        ms: sceneMs,
        build: buildScene,
        label: nodeLabel,
      );
      back.seek(900);
      back.seek(target);
      final atBack = lastPoses(backWriter);

      final looped = playAtFps(60, 3 * sceneMs + target, loop: true);

      expect(at60.leader, isNotNull);
      expect(at60.follower, isNotNull);
      expect(at60.leader?['x'] ?? 0, greaterThan(50));
      expect(at60.follower?['x'] ?? 0, greaterThan(50));

      expectSamePoses(at30, at60);
      expectSamePoses(atDirect, at60);
      expectSamePoses(atBack, at60);
      expectSamePoses(looped, at60);
    });

    test('detaches a node only an earlier build wrote once, and flushes at most once per show after detaches', () {
      final clock = ManualClock(0);
      final log = <String>[];
      final writer = FnWriter<String>(
        onWrite: (node, _) => log.add('write:$node'),
        onDetach: (node, _) => log.add('detach:$node'),
        onFlush: () => log.add('flush'),
      );
      var buildCount = 0;
      final timeline = createTimeline<String>(
        clock: clock,
        writer: writer,
        ms: 500,
        build: (engine) {
          buildCount += 1;
          final a = engine.element('a', const {'x': 0});
          a.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 400));
          if (buildCount == 1) engine.element('orphan', const {'x': 0});
        },
      );

      expect(countOf(log, 'flush'), 1);
      expect(log.last, 'flush');
      log.clear();

      timeline.seek(200);
      expect(countOf(log, 'flush'), 1);
      expect(countOf(log, 'detach:orphan'), 0);
      log.clear();

      // Seeking backwards rebuilds; build 2 does not write "orphan", so it is detached once before flush.
      timeline.seek(100);
      expect(countOf(log, 'detach:orphan'), 1);
      expect(countOf(log, 'flush'), 1);
      expect(log.indexOf('detach:orphan'), lessThan(log.indexOf('flush')));
      log.clear();

      // Another rebuild does not detach "orphan" again.
      timeline.seek(50);
      expect(countOf(log, 'detach:orphan'), 0);
      expect(countOf(log, 'flush'), 1);
    });

    test(
      'detaches once a node the previous build wrote and the new build removes',
      () {
        final clock = ManualClock(0);
        final log = <String>[];
        final writer = FnWriter<String>(
          onWrite: (node, _) => log.add('write:$node'),
          onDetach: (node, _) => log.add('detach:$node'),
        );
        var buildCount = 0;
        final timeline = createTimeline<String>(
          clock: clock,
          writer: writer,
          ms: 500,
          build: (engine) {
            buildCount += 1;
            final a = engine.element('a', const {'x': 0});
            if (buildCount > 1) a.remove();
          },
        );

        timeline.seek(200);
        log.clear();
        timeline.seek(100);

        expect(countOf(log, 'detach:a'), 1);
      },
    );

    test(
      'completes orphan detaches, flush and time update when a scene throws',
      () {
        final clock = ManualClock(0);
        final log = <String>[];
        final writer = FnWriter<String>(
          onWrite: (node, _) => log.add('write:$node'),
          onDetach: (node, _) => log.add('detach:$node'),
          onFlush: () => log.add('flush'),
        );
        var buildCount = 0;
        final timeline = createTimeline<String>(
          clock: clock,
          writer: writer,
          ms: 500,
          build: (engine) {
            buildCount += 1;
            final good = engine.element('good', const {'x': 0});
            good.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 400));
            if (buildCount == 1) {
              engine.element('orphan', const {'x': 0});
            } else {
              final bad = engine.element('bad', const {'x': 0});
              bad.run(
                Move<Null>((t, _, _, _) {
                  if (t >= 100) throw StateError('boom');
                  return {'x': t};
                }),
                null,
              );
            }
          },
        );

        timeline.seek(200);
        log.clear();

        expect(() => timeline.seek(150), throwsWithMessage('boom'));
        expect(timeline.time, 150);
        expect(countOf(log, 'detach:orphan'), 1);
        expect(countOf(log, 'flush'), 1);
        expect(log.indexOf('detach:orphan'), lessThan(log.indexOf('flush')));
      },
    );

    test('leaves one tick waiting across play, pause, play in one frame', () {
      final base = ManualClock(0);
      final clock = CountingClock(base);
      final writer = CollectingWriter<String>(base);
      final timeline = createTimeline<String>(
        clock: clock,
        writer: writer,
        ms: 500,
        build: (engine) {
          engine
              .element('a', const {'x': 0})
              .run(easeTo, const EaseToParams(to: {'x': 100}, ms: 400));
        },
      );

      timeline.play();
      timeline.pause();
      timeline.play();

      expect(clock.scheduledCount, 1);
      expect(timeline.playing, isTrue);

      base.step(100);
      expect(timeline.time, 100);
      expect(clock.scheduledCount, 2);
    });

    test('keeps its anchor when play is called while playing', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      final timeline = createTimeline<String>(
        clock: clock,
        writer: writer,
        ms: 500,
        build: (engine) {
          engine
              .element('a', const {'x': 0})
              .run(easeTo, const EaseToParams(to: {'x': 100}, ms: 400));
        },
      );

      timeline.play();
      clock.step(100);
      clock.set(150);
      timeline.play();
      clock.to(200);

      expect(timeline.time, 200);
    });

    test('stops at ms without loop, notifies listeners with playing false, and leaves the page clock idle', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      final timeline = createTimeline<String>(
        clock: clock,
        writer: writer,
        ms: 300,
        build: (engine) {
          engine
              .element('a', const {'x': 0})
              .run(easeTo, const EaseToParams(to: {'x': 100}, ms: 300));
        },
      );

      final events = <({double time, bool playing})>[];
      timeline.onTime(
        (time) => events.add((time: time, playing: timeline.playing)),
      );

      timeline.play();
      clock.step(150);
      clock.step(200);

      expect(timeline.playing, isFalse);
      expect(timeline.time, 300);
      expect(clock.pending(), isFalse);
      expect(events.last, (time: 300.0, playing: false));

      // Playing again from ms without loop restarts from 0.
      timeline.play();
      expect(timeline.playing, isTrue);
      expect(timeline.time, 0);
      expect(clock.pending(), isTrue);
    });

    test('rejects non-finite seek times and invalid ms, and clamps seek to [0, ms]', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<String>(clock);
      void build(Engine<String> engine) {
        engine.element('a', const {'x': 0});
      }

      for (final ms in [0.0, -10.0, double.nan, double.infinity]) {
        expect(
          () => createTimeline<String>(
            clock: clock,
            writer: writer,
            ms: ms,
            build: build,
          ),
          throwsRangeError,
        );
      }

      final timeline = createTimeline<String>(
        clock: clock,
        writer: writer,
        ms: 400,
        build: build,
      );
      expect(() => timeline.seek(double.nan), throwsRangeError);
      expect(() => timeline.seek(double.infinity), throwsRangeError);
      expect(() => timeline.seek(double.negativeInfinity), throwsRangeError);

      timeline.seek(-50);
      expect(timeline.time, 0);
      timeline.seek(999);
      expect(timeline.time, 400);
    });
  });

  // Dart keeps no globalThis registry: the facts a registered entry gave (ms, loop, poses(), cuts())
  // are read from the timeline itself.
  group('E80: timeline registration and poses()', () {
    test(
      'registers on globalThis.__gerakTimelines with ms, loop and poses()',
      () {
        final clock = ManualClock(0);
        final writer = CollectingWriter<TNode>(clock);
        final timeline = createTimeline<TNode>(
          clock: clock,
          writer: writer,
          ms: 400,
          loop: true,
          build: (engine) {
            engine.element(TNode(name: 'dot'), const {'x': 10});
          },
          label: nodeLabel,
        );
        expect(timeline.ms, 400);
        expect(timeline.poses(), {
          'dot#1': {'x': 10.0},
        });

        // No loop getter in Dart: a looping timeline keeps playing past ms and wraps.
        timeline.play();
        clock.to(500);
        expect(timeline.playing, isTrue);
        expect(timeline.time, 100);
      },
    );

    test(
      'keys poses by id, else name, else node, counting same labels from 1',
      () {
        final clock = ManualClock(0);
        final writer = CollectingWriter<TNode>(clock);
        final byId = TNode(id: 'hero', name: 'ignored');
        final byId2 = TNode(id: 'hero');
        final byName = TNode(name: 'box');
        final byNameEmptyId = TNode(id: '', name: 'box');
        final plain = TNode();
        final timeline = createTimeline<TNode>(
          clock: clock,
          writer: writer,
          ms: 500,
          build: (engine) {
            engine
                .element(byId, const {'x': 1})
                .run(easeTo, const EaseToParams(to: {'x': 101}, ms: 500));
            engine.element(byId2, const {'x': 2});
            engine.element(byName, const {'y': 3});
            engine.element(byNameEmptyId, const {'y': 4});
            engine.element(plain, const {'opacity': 0.5});
          },
          label: nodeLabel,
        );
        timeline.seek(500);
        expect(timeline.poses(), {
          'hero#1': {'x': 101.0},
          'hero#2': {'x': 2.0},
          'box#1': {'y': 3.0},
          'box#2': {'y': 4.0},
          'node#1': {'opacity': 0.5},
        });
      },
    );

    test('clears poses from an earlier build on backward seek rebuild', () {
      final clock = ManualClock(0);
      final writer = CollectingWriter<TNode>(clock);
      var buildCount = 0;
      final timeline = createTimeline<TNode>(
        clock: clock,
        writer: writer,
        ms: 500,
        build: (engine) {
          buildCount += 1;
          engine.element(TNode(name: 'kept'), {'x': buildCount * 10.0});
          if (buildCount == 1) {
            engine.element(TNode(name: 'onlyFirst'), const {'x': 99});
          }
        },
        label: nodeLabel,
      );
      expect(timeline.poses(), {
        'kept#1': {'x': 10.0},
        'onlyFirst#1': {'x': 99.0},
      });

      timeline.seek(200);
      timeline.seek(100);
      expect(timeline.poses(), {
        'kept#1': {'x': 20.0},
      });
    });

    test('forwards cut to the writer before write, lists t=0 cuts in cuts(), and clears on rebuild', () {
      final clock = ManualClock(0);
      final log = <String>[];
      final writer = FnWriter<TNode>(
        onWrite: (node, _) => log.add('write:${node.name}'),
        onDetach: (node, _) => log.add('detach:${node.name}'),
        onCut: (node) => log.add('cut:${node.name}'),
      );
      var buildCount = 0;
      final timeline = createTimeline<TNode>(
        clock: clock,
        writer: writer,
        ms: 500,
        build: (engine) {
          buildCount += 1;
          final a = engine.element(TNode(name: 'a'), const {'x': 0});
          final b = engine.element(TNode(name: 'b'), const {'x': 0});
          if (buildCount == 1) a.cut();
          a.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 400));
          b.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 400));
          // Cut b later (not at scene time 0)
          var cutLater = false;
          b.run(
            Move<Null>((t, _, _, _) {
              if (t >= 100 && !cutLater) {
                cutLater = true;
                b.cut();
              }
              return {'x': t};
            }),
            null,
            lane: 'later',
          );
        },
        label: nodeLabel,
      );
      final cutAt = log.indexOf('cut:a');
      expect(cutAt, greaterThanOrEqualTo(0));
      expect(log[cutAt + 1], 'write:a');
      expect(timeline.cuts(), ['a#1']);

      // Advancing past 100ms triggers b.cut() at t > 0, which must not appear in cuts().
      timeline.seek(200);
      expect(timeline.cuts(), ['a#1']);

      // Backward seek rebuilds without a.cut(), clearing cuts().
      timeline.seek(100);
      expect(timeline.cuts(), <String>[]);
    });
  });

  group('E86: timeline kept places, stable labels, and dispose', () {
    String placeLabel(PlaceItem node) => node.name;

    test("keeps a removed node's place across seek-back and reproduces the same poses", () {
      final a = PlaceItem('a');
      final b = PlaceItem('b');
      final c = PlaceItem('c');
      final parent = [a, b, c];
      final pw = PlaceWriter(parent);
      final clock = ManualClock(0);

      void build(Engine<PlaceItem> engine) {
        engine.element(a, const {'x': 0});
        final eb = engine.element(b, const {'x': 0});
        engine.element(c, const {'x': 0});
        eb.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 500));
        eb.remove(at: 400);
      }

      final timeline = createTimeline<PlaceItem>(
        clock: clock,
        writer: pw.writer,
        ms: 800,
        build: build,
        label: placeLabel,
      );

      timeline.seek(600);
      expect(parent[0], same(a));
      expect(parent[1].placeholder, isTrue);
      expect(parent[2], same(c));
      expect(pw.detaches, [(node: b, keep: true)]);

      timeline.seek(200);
      expect(parent, [a, b, c]);

      final freshParent = [a, b, c];
      final freshPw = PlaceWriter(freshParent);
      final fresh = createTimeline<PlaceItem>(
        clock: ManualClock(0),
        writer: freshPw.writer,
        ms: 800,
        build: build,
        label: placeLabel,
      );
      fresh.seek(200);
      expect(pw.lastPoses[b], equals(freshPw.lastPoses[b]));

      timeline.seek(600);
      expect(parent[1].placeholder, isTrue);
      timeline.seek(200);
      expect(parent, [a, b, c]);
      expect(pw.lastPoses[b], equals(freshPw.lastPoses[b]));
    });

    test('matches exit poses and detach time with remove({ at }) vs cross(time, at)', () {
      final node = PlaceItem('box');
      final clockA = ManualClock(0);
      final writerA = CollectingWriter<PlaceItem>(clockA);
      final timelineA = createTimeline<PlaceItem>(
        clock: clockA,
        writer: writerA,
        ms: 800,
        build: (engine) {
          final el = engine.element(node, const {'x': 0, 'opacity': 1});
          el.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 600));
          el.removeWith(
            easeTo,
            const EaseToParams(to: {'opacity': 0}, ms: 100),
            at: 400,
          );
        },
        label: placeLabel,
      );

      final clockB = ManualClock(0);
      final writerB = CollectingWriter<PlaceItem>(clockB);
      final timelineB = createTimeline<PlaceItem>(
        clock: clockB,
        writer: writerB,
        ms: 800,
        build: (engine) {
          final el = engine.element(node, const {'x': 0, 'opacity': 1});
          el.run(easeTo, const EaseToParams(to: {'x': 100}, ms: 600));
          engine.cross(engine.time(), 400, (_) {
            el.removeWith(
              easeTo,
              const EaseToParams(to: {'opacity': 0}, ms: 100),
            );
          });
        },
        label: placeLabel,
      );

      timelineA.seek(450);
      timelineB.seek(400);
      timelineB.seek(450);
      expect(
        writerA.poseAt(node, double.infinity),
        equals(writerB.poseAt(node, double.infinity)),
      );

      timelineA.seek(600);
      timelineB.seek(600);
      expect(writerA.detached, hasLength(1));
      expect(writerB.detached, hasLength(1));
      expect(writerA.detached[0].keep, isTrue);
    });

    test('keeps same-named node numbering stable in poses() and cuts() after an earlier node is removed', () {
      final n1 = PlaceItem('item');
      final n2 = PlaceItem('item');
      final clock = ManualClock(0);
      final writer = CollectingWriter<PlaceItem>(clock);
      final timeline = createTimeline<PlaceItem>(
        clock: clock,
        writer: writer,
        ms: 800,
        build: (engine) {
          final e1 = engine.element(n1, const {'x': 0});
          final e2 = engine.element(n2, const {'x': 10});
          e2.cut();
          e1.remove(at: 400);
        },
        label: placeLabel,
      );

      expect(timeline.poses().keys.toList(), ['item#1', 'item#2']);
      expect(timeline.cuts(), ['item#2']);

      timeline.seek(600);
      expect(timeline.poses().keys.toList(), ['item#2']);
      expect(timeline.cuts(), ['item#2']);
    });

    test('dispose() detaches kept nodes for good, removes timeline registration, throws on play/seek, and does not dispose writer', () {
      // Dart keeps no registration, so only the registration checks are left out.
      final a = PlaceItem('a');
      final b = PlaceItem('b');
      final parent = [a, b];
      final pw = PlaceWriter(parent);
      final clock = ManualClock(0);

      final timeline = createTimeline<PlaceItem>(
        clock: clock,
        writer: pw.writer,
        ms: 800,
        build: (engine) {
          engine.element(a, const {'x': 0});
          final eb = engine.element(b, const {'x': 0});
          eb.remove(at: 400);
        },
        label: placeLabel,
      );

      timeline.seek(600);
      expect(parent[1].placeholder, isTrue);

      timeline.dispose();
      timeline.dispose();
      expect(parent, [a]);
      expect(pw.wasDisposed(), isFalse);
      final afterDispose = throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          'gerak: timeline used after dispose',
        ),
      );
      expect(() => timeline.seek(100), afterDispose);
      expect(() => timeline.play(), afterDispose);
      expect(() => timeline.pause(), returnsNormally);
    });

    test(
      'restores a removed node in its place when a looping timeline wraps',
      () {
        final a = PlaceItem('a');
        final b = PlaceItem('b');
        final c = PlaceItem('c');
        final parent = [a, b, c];
        final pw = PlaceWriter(parent);
        final clock = ManualClock(0);

        final timeline = createTimeline<PlaceItem>(
          clock: clock,
          writer: pw.writer,
          ms: 500,
          loop: true,
          build: (engine) {
            engine.element(a, const {'x': 0});
            final eb = engine.element(b, const {'x': 0});
            engine.element(c, const {'x': 0});
            eb.remove(at: 300);
          },
          label: placeLabel,
        );

        timeline.play();
        clock.to(400);
        expect(parent[1].placeholder, isTrue);

        clock.to(600);
        expect(parent, [a, b, c]);
        timeline.dispose();
      },
    );
  });

  group("E91: engine.time() in a timeline's build is scene time", () {
    test('reads 0 at the build and a scene time at a crossing, whatever the page clock reads', () {
      final clock = ManualClock(50000);
      final writer = CollectingWriter<TNode>(clock);
      final seen = <double>[];
      final timeline = createTimeline<TNode>(
        clock: clock,
        writer: writer,
        ms: sceneMs,
        build: (engine) {
          seen.add(engine.time().current);
          engine
              .element(leaderNode, const {'x': 0})
              .run(easeTo, const EaseToParams(to: {'x': 100}, ms: 800));
          engine.cross(
            engine.time(),
            300,
            (_) => seen.add(engine.time().current),
          );
        },
        label: nodeLabel,
      );
      timeline.seek(target);

      expect(seen[0], 0);
      expect(seen[1], greaterThanOrEqualTo(300));
      expect(seen[1], lessThanOrEqualTo(target));
      timeline.dispose();
    });
  });

  test(
    'a seek back and dispose each dispose the engine they are done with',
    () {
      final clock = ManualClock();
      final engines = <Engine<TNode>>[];
      final timeline = createTimeline<TNode>(
        clock: clock,
        writer: CollectingWriter<TNode>(clock),
        ms: sceneMs,
        build: engines.add,
        label: nodeLabel,
      );
      timeline
        ..seek(target)
        ..seek(0);
      expect(engines, hasLength(2));
      expect([for (final engine in engines) engine.disposed], [true, false]);
      timeline.dispose();
      expect(engines.last.disposed, isTrue);
    },
  );
}
