import 'package:flutter_test/flutter_test.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:jar/src/domain/cookie.dart';
import 'package:jar/src/domain/flavour.dart';
import 'package:jar/src/domain/jar_effect.dart';
import 'package:jar/src/motion/title_stage.dart';

void main() {
  late ManualClock clock;
  late TitleStage title;

  setUp(() {
    clock = ManualClock();
    title = TitleStage(clock: clock, text: 'Jar!');
  });
  tearDown(() => title.dispose());

  /// Steps the clock in frames of 16 ms for [ms].
  void run(double ms) {
    for (var t = 0.0; t < ms; t += 16) {
      clock.step(16);
    }
  }

  test('splits the title into letters, each hidden above its place', () {
    expect(title.split.pieces.map((p) => p.text), ['J', 'a', 'r', '!']);
    for (final node in title.split.nodes) {
      expect(node.pose['y'], -40);
      expect(node.opacity, 0);
    }
  });

  test('drops the letters in one after another', () {
    run(80);
    final ys = [for (final node in title.split.nodes) node.pose['y']!];
    expect(ys.first, greaterThan(ys.last));
    run(3000);
    for (final node in title.split.nodes) {
      expect(node.pose['y'], 0);
      expect(node.opacity, 1);
    }
  });

  test('hops in a wave when a cookie lands, and only then', () {
    run(3000);
    title.play(LidMoved(sealed: true));
    run(48);
    expect(title.split.nodes.every((n) => n.pose['y'] == 0), isTrue);

    final cookie = Cookie(id: 1, flavour: Flavour.oat);
    title.play(CookieAdded(cookie, [cookie]));
    run(48);
    final ys = [for (final node in title.split.nodes) node.pose['y']!];
    expect(ys.first, lessThan(0));
    expect(ys.first, lessThan(ys.last));
    run(3000);
    expect(title.split.nodes.every((n) => n.pose['y'] == 0), isTrue);
  });
}
