import 'package:flutter_test/flutter_test.dart';
import 'package:jar/src/domain/flavour.dart';
import 'package:jar/src/domain/jar_effect.dart';
import 'package:jar/src/domain/jar_state.dart';
import 'package:jar/src/motion/jar_motion.dart';
import 'package:jar/src/state/jar_controller.dart';

final class RecordingMotion implements JarMotion {
  final played = <JarEffect>[];

  @override
  void play(JarEffect effect) => played.add(effect);
}

void main() {
  late RecordingMotion motion;
  late JarController jar;
  late int notified;

  setUp(() {
    motion = RecordingMotion();
    jar = JarController(motion: motion, pickFlavour: () => Flavour.ginger);
    notified = 0;
    jar.addListener(() => notified += 1);
  });

  test('starts open and empty', () {
    expect(jar.state, isA<OpenJar>());
    expect(jar.canAdd, isTrue);
    expect(jar.canTake, isFalse);
    expect(jar.isSealed, isFalse);
  });

  test('add gives each cookie a new id and the picked flavour', () {
    jar
      ..add()
      ..add();
    expect(jar.state.cookies.map((c) => c.id), [1, 2]);
    expect(jar.state.cookies.every((c) => c.flavour == Flavour.ginger), isTrue);
    expect(motion.played, everyElement(isA<CookieAdded>()));
    expect(notified, 2);
  });

  test('stops adding at capacity without playing or notifying', () {
    for (var i = 0; i < jarCapacity + 2; i++) {
      jar.add();
    }
    expect(jar.state.cookies, hasLength(jarCapacity));
    expect(jar.canAdd, isFalse);
    expect(motion.played, hasLength(jarCapacity));
    expect(notified, jarCapacity);
  });

  test('take hands the newest cookie to the motion', () {
    jar
      ..add()
      ..add()
      ..take();
    expect(jar.state.cookies.map((c) => c.id), [1]);
    expect((motion.played.last as CookieTaken).cookie.id, 2);
  });

  test('a sealed jar plays nothing for add or take', () {
    jar
      ..add()
      ..toggleLid();
    final before = motion.played.length;
    jar
      ..add()
      ..take();
    expect(jar.isSealed, isTrue);
    expect(jar.canAdd, isFalse);
    expect(jar.canTake, isFalse);
    expect(motion.played, hasLength(before));
  });

  test('toggleLid seals and opens, playing the lid each time', () {
    jar
      ..toggleLid()
      ..toggleLid();
    expect(jar.isSealed, isFalse);
    expect(motion.played.whereType<LidMoved>().map((e) => e.sealed), [
      true,
      false,
    ]);
  });
}
