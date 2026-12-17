import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:gerak/moves.dart';

import '../domain/bumper_script.dart';
import 'bumper_parts.dart';

/// Schedules one cycle on [engine], whose clock starts at scene time 0: the same beats and timings
/// as the web bumper. Each part starts hidden at rest and ends hidden again, so the loop joins up.
void buildCycle(Engine<Object> engine, BumperParts parts) {
  const start = Script.startMs;
  const exit = Script.exitMs;

  final scene = engine.element(parts.scene, {
    'scale': 1.08,
    'y': 12,
    'opacity': 1,
  });
  scene.run(
    easeTo,
    EaseToParams(
      to: const {'scale': 1, 'y': 0},
      ms: 1200,
      ease: Eases.cubicOut,
    ),
    at: start,
  );

  // Beat 1: the badge and the kinetic title.
  final badge = engine.element(parts.badge, {'y': -28, 'opacity': 0});
  badge
    ..run(
      springTo,
      const SpringToParams(to: {'y': 0}, stiffness: 200, damping: 18),
      at: start + 80,
    )
    ..run(
      easeTo,
      EaseToParams(to: const {'opacity': 1}, ms: 260, ease: Eases.quadOut),
      at: start + 80,
    );

  final letters = <GerakElement<Object>>[];
  for (final (i, node) in parts.letters.indexed) {
    final at = Script.letterAt(i);
    final letter = engine.element(node, {
      'y': -110,
      'rotate': -18,
      'scale': 0.7,
      'opacity': 0,
    });
    letter
      ..run(
        arc,
        const ArcParams(
          to: {'y': 0, 'rotate': 0, 'scale': 1},
          ms: 540,
          height: 32,
        ),
        at: at,
      )
      ..run(
        easeTo,
        EaseToParams(to: const {'opacity': 1}, ms: 220, ease: Eases.quadOut),
        at: at,
      )
      // A spin kick on its own lane, so the letter wobbles about its foot as it lands.
      ..run(
        kick,
        const KickParams(speed: {'rotate': 140}),
        lane: 'settle',
        at: at + 540,
      );
    letters.add(letter);
  }

  // Beat 2: the accent bar wipes, the dot hops along it, the pills rise.
  final bar = engine.element(parts.bar, {'scaleX': 0, 'opacity': 1});
  bar.run(
    easeTo,
    EaseToParams(to: const {'scaleX': 1}, ms: 560, ease: Eases.expoOut),
    at: start + 760,
  );

  final dot = engine.element(parts.dot, {
    'x': -20,
    'y': 0,
    'scale': 0,
    'opacity': 0,
  });
  dot
    ..run(
      easeTo,
      EaseToParams(
        to: const {'scale': 1, 'opacity': 1},
        ms: 200,
        ease: Eases.backOut,
      ),
      at: start + 820,
    )
    ..run(
      arc,
      const ArcParams(to: {'x': 430, 'y': 0}, ms: 720, height: -54),
      at: start + 900,
    )
    ..run(
      kick,
      const KickParams(speed: {'y': -260}, stiffness: 220, damping: 11),
      lane: 'hop',
      at: start + 1620,
    );

  final rise = backEase(amount: 1.4, direction: EaseDirection.outward);
  final pills = [
    for (final (i, node) in parts.pills.indexed)
      engine.element(node, {'y': 36, 'scale': 0.85, 'opacity': 0})
        ..run(
          easeTo,
          EaseToParams(to: const {'y': 0, 'scale': 1}, ms: 440, ease: rise),
          at: Script.pillAt(i),
        )
        ..run(
          easeTo,
          EaseToParams(to: const {'opacity': 1}, ms: 200, ease: Eases.quadOut),
          at: Script.pillAt(i),
        ),
  ];

  // Beat 3: a clean exit before the loop.
  badge.run(
    easeTo,
    EaseToParams(
      to: const {'y': -24, 'opacity': 0},
      ms: 420,
      ease: Eases.cubicIn,
    ),
    at: exit,
  );
  bar.run(
    easeTo,
    EaseToParams(
      to: const {'scaleX': 0, 'opacity': 0},
      ms: 420,
      ease: Eases.cubicIn,
    ),
    at: exit + 80,
  );
  dot.run(
    easeTo,
    EaseToParams(
      to: const {'scale': 0, 'opacity': 0},
      ms: 340,
      ease: Eases.backIn,
    ),
    at: exit + 40,
  );
  for (final (i, letter) in letters.indexed) {
    letter.run(
      easeTo,
      EaseToParams(
        to: const {'y': 40, 'scale': 0.85, 'opacity': 0},
        ms: 380,
        ease: Eases.cubicIn,
      ),
      at: exit + i * 45,
    );
  }
  for (final (i, pill) in pills.indexed) {
    pill.run(
      easeTo,
      EaseToParams(
        to: const {'y': 28, 'opacity': 0},
        ms: 360,
        ease: Eases.cubicIn,
      ),
      at: exit + 60 + i * 50,
    );
  }
  scene.run(
    easeTo,
    EaseToParams(
      to: const {'scale': 0.96, 'opacity': 0},
      ms: 460,
      ease: Eases.cubicIn,
    ),
    at: exit + 180,
  );
}
