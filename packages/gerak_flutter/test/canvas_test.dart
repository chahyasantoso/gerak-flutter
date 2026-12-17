import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

final class Dot {
  final String name;
  Dot(this.name);
}

void main() {
  group('CanvasWriter', () {
    test('paints in z order, then in first-write order', () {
      final writer = CanvasWriter<Dot>(draw: (_, _, _) {});
      final a = Dot('a'), b = Dot('b'), c = Dot('c');
      writer.write(a, const {'z': 2});
      writer.write(b, const {});
      writer.write(c, const {'z': -1});
      writer.write(b, const {'x': 1});
      expect([for (final dot in writer.painted) dot.name], ['c', 'b', 'a']);
    });

    test('asks to paint on a flush only after a change', () {
      final writer = CanvasWriter<Dot>(draw: (_, _, _) {});
      var paints = 0;
      writer.addListener(() => paints += 1);
      writer.flush();
      expect(paints, 0);
      writer.write(Dot('a'), const {'x': 1});
      writer.flush();
      writer.flush();
      expect(paints, 1);
    });

    test('a node kept out comes back in its old place', () {
      final writer = CanvasWriter<Dot>(draw: (_, _, _) {});
      final a = Dot('a'), b = Dot('b');
      writer.write(a, const {});
      writer.write(b, const {});
      writer.detach(a, keep: true);
      expect([for (final dot in writer.painted) dot.name], ['b']);
      writer.write(a, const {});
      expect([for (final dot in writer.painted) dot.name], ['a', 'b']);
      writer.detach(a);
      writer.write(a, const {});
      expect([for (final dot in writer.painted) dot.name], ['b', 'a']);
    });

    test('draws each node moved, turned and skipped when faded out', () {
      final drawn = <String, Offset>{};
      final writer = CanvasWriter<Dot>(
        draw: (canvas, dot, _) {
          final m = canvas.getTransform();
          drawn[dot.name] = Offset(m[12], m[13]);
        },
      );
      writer.write(Dot('a'), const {'x': 30, 'y': 4});
      writer.write(Dot('gone'), const {'x': 1, 'opacity': 0});
      final recorder = PictureRecorder();
      writer.paint(Canvas(recorder));
      recorder.endRecording().dispose();
      expect(drawn, {'a': const Offset(30, 4)});
    });

    test('selfFade skips saveLayer and forwards pose opacity to draw', () {
      final seen = <String, double?>{};
      final writer = CanvasWriter<Dot>(
        selfFade: true,
        draw: (canvas, dot, pose) {
          seen[dot.name] = pose['opacity'];
          expect(canvas.getSaveCount(), 2);
        },
      );
      writer.write(Dot('faded'), const {'opacity': 0.35});
      final recorder = PictureRecorder();
      writer.paint(Canvas(recorder));
      recorder.endRecording().dispose();
      expect(seen['faded'], 0.35);
    });

    test('updates paint order when z changes and preserves cached order', () {
      final writer = CanvasWriter<Dot>(draw: (_, _, _) {});
      final a = Dot('a'), b = Dot('b'), c = Dot('c');
      writer.write(a, const {'z': 1});
      writer.write(b, const {'z': 2});
      writer.write(c, const {'z': 3});
      expect([for (final d in writer.painted) d.name], ['a', 'b', 'c']);
      writer.write(c, const {'z': 0, 'x': 5});
      expect([for (final d in writer.painted) d.name], ['c', 'a', 'b']);
      writer.detach(a);
      expect([for (final d in writer.painted) d.name], ['c', 'b']);
    });

    test('a write after dispose throws', () {
      final writer = CanvasWriter<Dot>(draw: (_, _, _) {})..dispose();
      expect(
        () => writer.write(Dot('a'), const {}),
        throwsA(isA<StateError>()),
      );
    });
  });

  testWidgets('a GerakCanvas repaints when its writer flushes', (tester) async {
    var draws = 0;
    final writer = CanvasWriter<Dot>(draw: (_, _, _) => draws += 1);
    final clock = ManualClock(0);
    final engine = createEngine(clock: clock, writer: writer);
    await tester.pumpWidget(
      GerakCanvas(writer: writer, size: const Size(100, 100)),
    );
    engine.element(Dot('a'), const {'x': 10});
    clock.to(16);
    await tester.pump();
    expect(draws, 1);
    await tester.pump();
    expect(draws, 1);
  });

  group('routeWriters', () {
    test('sends each node to the writer of its kind and throws for others', () {
      final widgets = WidgetWriter();
      final dots = CanvasWriter<Dot>(draw: (_, _, _) {});
      final routed = routeWriters(widgets, dots);
      final node = GerakNode();
      final dot = Dot('d');
      routed.write(node, const {'x': 3});
      routed.write(dot, const {'x': 4});
      expect(node.pose, {'x': 3});
      expect(dots.painted, [dot]);
      expect(() => routed.write('text', const {}), throwsArgumentError);
    });
  });

  test('composeWriters forwards to every writer in order', () {
    final clock = ManualClock(0);
    final first = CollectingWriter<String>(clock);
    final second = CollectingWriter<String>(clock);
    final both = composeWriters([first, second]);
    both.write('n', const {'x': 1});
    both.flush();
    expect(first.writes.single.pose, {'x': 1});
    expect(second.flushes, [0]);
  });
}
