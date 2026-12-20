import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:test/test.dart';

/// A sheet of three rows on a manual clock, with the number it follows.
final class _Sheet {
  final clock = ManualClock(0);
  late final writer = CollectingWriter<String>(clock);
  late final engine = createEngine<String>(clock: clock, writer: writer);
  late final share = engine.value(0);
  late final SheetCascade<String> rows;

  _Sheet({bool calm = false}) {
    rows = SheetCascade<String>(engine, (name) => name, 'row', calm: calm)
      ..follow(share, const [0, 1, 2]);
  }

  /// Row [i]'s opacity as drawn: its hold node's times its way-in node's.
  double opacity(int i) =>
      (pose('row $i')['opacity'] ?? 1) * (pose('row $i in')['opacity'] ?? 1);

  Pose pose(String node) => writer.writes
      .lastWhere(
        (w) => w.node == node,
        orElse: () => Written(0, node, const {}),
      )
      .pose;

  void frames(int count, {double? share}) {
    for (var i = 0; i < count; i += 1) {
      if (share != null) this.share.set(share);
      clock.step(1000 / 60);
    }
  }
}

void main() {
  group('SheetCascade', () {
    test(
      'rows wait unseen until the sheet is nearly up, then come in top first',
      () {
        final s = _Sheet();
        s.rows.arrive(s.share, now: 0, order: const [0, 1, 2]);
        s.frames(3, share: 0.5);
        expect([s.opacity(0), s.opacity(1), s.opacity(2)], [0, 0, 0]);

        s.frames(1, share: 0.85);
        s.frames(9);
        expect(
          s.opacity(2),
          greaterThan(0),
          reason: 'all three are on their way',
        );
        expect(
          s.opacity(0),
          greaterThan(s.opacity(1)),
          reason: 'the top row leads',
        );
        expect(s.opacity(1), greaterThan(s.opacity(2)));

        s.frames(60, share: 1);
        for (final i in [0, 1, 2]) {
          expect(s.opacity(i), closeTo(1, 1e-9));
          expect(s.pose('row $i in')['y'], closeTo(0, 1e-9));
        }
      },
    );

    test('a pull down gathers the bottom row first, and springing up brings it back', () {
      final s = _Sheet();
      s.rows.arrive(s.share, now: 1, order: const [0, 1, 2]);
      s.share.set(1, jump: true);
      s.frames(60);
      s.frames(1, share: 0.9);
      expect(
        s.opacity(2),
        lessThan(s.opacity(0)),
        reason: 'bottom row goes first',
      );
      expect(s.pose('row 2')['y'], greaterThan(0));
      s.frames(1, share: 0.6);
      expect([
        s.opacity(0),
        s.opacity(1),
        s.opacity(2),
      ], everyElement(closeTo(0, 1e-9)));
      s.frames(1, share: 1);
      expect([
        s.opacity(0),
        s.opacity(1),
        s.opacity(2),
      ], everyElement(closeTo(1, 1e-9)));
    });

    test('the cascade plays once per arrive, not again when the sheet springs back up', () {
      final s = _Sheet();
      s.rows.arrive(s.share, now: 0, order: const [0, 1, 2]);
      s.frames(1, share: 1);
      s.frames(60);
      final writes = s.writer.writes.where((w) => w.node == 'row 0 in').length;
      s.frames(1, share: 0.5);
      s.frames(1, share: 1);
      s.frames(30);
      expect(s.writer.writes.where((w) => w.node == 'row 0 in').length, writes);
    });

    test('stopping the wait keeps the rows out', () {
      final s = _Sheet();
      s.rows.arrive(s.share, now: 0, order: const [0, 1, 2])();
      s.frames(1, share: 1);
      s.frames(30);
      expect(s.opacity(0), 0);
    });

    test('calm rows are in at once and only fade, all together, as the sheet is pulled', () {
      final s = _Sheet(calm: true);
      s.rows.arrive(s.share, now: 0, order: const [0, 1, 2]);
      s.share.set(1, jump: true);
      s.frames(3);
      expect(s.opacity(0), closeTo(1, 1e-9));
      s.frames(1, share: 0.9);
      expect(s.opacity(0), closeTo(s.opacity(2), 1e-9));
      expect(s.pose('row 2')['y'], 0);
    });

    test('rejects a hold span outside (0, 1]', () {
      final engine = createEngine<String>(
        clock: ManualClock(0),
        writer: CollectingWriter(ManualClock(0)),
      );
      expect(
        () => SheetCascade<String>(engine, (n) => n, 'row', holdSpan: 0),
        throwsArgumentError,
      );
    });
  });
}
