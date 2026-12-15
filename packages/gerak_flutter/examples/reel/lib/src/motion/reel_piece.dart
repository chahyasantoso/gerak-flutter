import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/reel_script.dart';
import 'reel_parts.dart';

/// Schedules the piece on [engine], whose clock starts at scene time 0, with the web reel's moves
/// and timings: the letters arc down one after another and wobble as they land, the bar grows, and
/// the dot springs in and hops.
void buildPiece(Engine<Object> engine, ReelParts parts) {
  for (final (i, node) in parts.letters.indexed) {
    final at = Script.letterAt(i);
    engine.element(node, {'y': -160, 'rotate': -24, 'opacity': 0})
      ..run(
        arc,
        const ArcParams(
          to: {'y': 0, 'rotate': 0},
          ms: Script.letterMs,
          height: 40,
        ),
        at: at,
      )
      ..run(
        easeTo,
        EaseToParams(
          to: const {'opacity': 1},
          ms: Script.fadeMs,
          ease: Eases.quadOut,
        ),
        at: at,
      )
      ..run(
        kick,
        const KickParams(speed: {'rotate': 160}),
        lane: 'settle',
        at: at + Script.letterMs,
      );
  }

  engine
      .element(parts.bar, {'scaleX': 0})
      .run(
        easeTo,
        EaseToParams(
          to: const {'scaleX': 1},
          ms: Script.barMs,
          ease: Eases.cubicOut,
        ),
        at: Script.barAtMs,
      );

  engine.element(parts.dot, {'x': -320, 'opacity': 0})
    ..run(
      springTo,
      const SpringToParams(to: {'x': 0}, stiffness: 120, damping: 16),
      at: Script.dotAtMs,
    )
    ..run(
      easeTo,
      const EaseToParams(to: {'opacity': 1}, ms: 200),
      at: Script.dotAtMs,
    )
    ..run(
      kick,
      const KickParams(speed: {'y': -520}, stiffness: 200, damping: 9),
      lane: 'hop',
      at: Script.hopAtMs,
    );
}
