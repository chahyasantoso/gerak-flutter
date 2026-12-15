import 'package:flutter_test/flutter_test.dart';
import 'package:jar/src/domain/jar_effect.dart';
import 'package:jar/src/motion/jar_motion.dart';
import 'package:jar/src/motion/motion_group.dart';

final class Recording implements JarMotion {
  final List<(String, JarEffect)> log;
  final String name;
  Recording(this.log, this.name);

  @override
  void play(JarEffect effect) => log.add((name, effect));
}

void main() {
  test('plays each effect on every part, in order', () {
    final log = <(String, JarEffect)>[];
    const effect = LidMoved(sealed: true);
    MotionGroup([Recording(log, 'jar'), Recording(log, 'title')]).play(effect);
    expect(log, [('jar', effect), ('title', effect)]);
  });
}
