import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/jar_effect.dart';
import 'jar_motion.dart';

/// The page's title, split into letters: they drop in one after another, and hop in a wave each
/// time a cookie lands.
final class TitleStage implements JarMotion {
  /// The letters, for the title's [SplitText].
  final TextSplit split;
  late final Engine<Object> _engine;

  /// The engine the title moves on, which the jar's status line shares.
  Engine<Object> get engine => _engine;
  late final List<GerakElement<Object>> _letters;

  TitleStage({required Clock clock, String text = 'Cookie jar'})
    : split = splitText(text, name: 'title') {
    _engine = createEngine(clock: clock, writer: WidgetWriter());
    _letters = [
      for (final node in split.nodes)
        _engine.element(node, const {'y': -40, 'opacity': 0}),
    ];
    _each(
      each: 60,
      (letter, at) => letter.run(
        springTo,
        const SpringToParams(to: {'y': 0, 'opacity': 1}, stiffness: 220),
        at: at,
      ),
    );
  }

  @override
  void play(JarEffect effect) {
    if (effect is! CookieAdded) return;
    _each(
      each: 35,
      (letter, at) => letter.run(
        kick,
        const KickParams(speed: {'y': -260}, rest: {'y': 0}),
        at: at,
      ),
    );
  }

  /// Calls [start] for every letter with a start time [each] ms after the one before.
  void _each(
    void Function(GerakElement<Object> letter, double at) start, {
    required double each,
  }) {
    final now = _engine.time().current;
    for (final (i, letter) in _letters.indexed) {
      start(letter, now + stagger(i, _letters.length, each: each));
    }
  }

  void dispose() {
    _engine.dispose();
    split.dispose();
  }
}
