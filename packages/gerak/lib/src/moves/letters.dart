import 'dart:math' as math;

import '../../gerak.dart';

/// What a letter's move is told: its [place] in the wave of letters that come or go together
/// (the first is 0), for a stagger, whether motion is reduced ([calm]), and how long to wait
/// before the wave starts ([delay], in ms), as for new letters waiting for old ones to go.
typedef LetterCue = ({int place, bool calm, double delay});

/// How letters come and go, for `SwapText` and `TypedText`: [from] is a new letter's pose before
/// [letterIn] runs, and [letterOut] takes an old one away, starting from its pose as it is, since
/// a letter can go while still coming in. [outMs] is how long [count] letters take to clear, so a
/// new text can wait for the old one.
typedef LetterMoves = ({
  Pose Function({bool calm}) from,
  Move<LetterCue> letterIn,
  Move<LetterCue> letterOut,
  double Function(int count, {bool calm}) outMs,
});

/// A typed letter drops in from above, swinging a little, and lands with a bounce; an old one
/// tips over and falls away. Calm, they only fade.
final LetterMoves dropLetters = (
  from: ({bool calm = false}) =>
      calm ? const {'opacity': 0} : const {'y': -46, 'opacity': 0},
  letterIn: Move<LetterCue>((t, _, cue, _) {
    t -= cue.delay;
    final ms = cue.calm ? 180.0 : 520.0;
    if (t >= ms + 1) return null;
    final u = (t / ms).clamp(0.0, 1.0);
    if (cue.calm) return {'opacity': u};
    // A damped bounce: down past its place, back up, and still.
    final fall = 1 - math.exp(-6 * u) * math.cos(9 * u);
    return {
      'y': -46 * (1 - fall),
      'rotate': -14 * math.exp(-5 * u) * math.cos(7 * u),
      'opacity': (u * 4).clamp(0.0, 1.0),
    };
  }, name: 'drop in'),
  letterOut: Move<LetterCue>((t, start, cue, _) {
    final ms = cue.calm ? 140.0 : 300.0;
    if (t >= ms + 1) return null;
    final u = (t / ms).clamp(0.0, 1.0);
    if (cue.calm) return {'opacity': 1 - u};
    final from = start.pose['y'] ?? 0;
    return {'y': from + 40 * u * u, 'rotate': 35 * u, 'opacity': 1 - u};
  }, name: 'drop out'),
  outMs: (count, {bool calm = false}) => calm ? 140 : 300,
);

const _riseStaggerMs = 26.0;
const _riseMs = 420.0;
const _riseOutMs = 260.0;

/// Letters rise in one after another, tipping up as they come; old ones lift and fade out, a
/// little apart. Calm, they only fade, all together.
final LetterMoves riseLetters = (
  from: ({bool calm = false}) => calm
      ? const {'opacity': 0}
      : const {'y': 30, 'rotateX': -80, 'opacity': 0},
  letterIn: Move<LetterCue>((t, _, cue, _) {
    t -= cue.delay;
    final ms = cue.calm ? 200.0 : _riseMs;
    final delay = cue.calm ? 0.0 : cue.place * _riseStaggerMs;
    if (t >= delay + ms + 1) return null;
    final u = ((t - delay) / ms).clamp(0.0, 1.0);
    if (cue.calm) return {'opacity': u};
    final e = 1 - (1 - u) * (1 - u) * (1 - u);
    return {
      'y': 30 * (1 - e),
      'rotateX': -80 * (1 - e),
      'opacity': (u * 2.5).clamp(0.0, 1.0),
    };
  }, name: 'rise in'),
  letterOut: Move<LetterCue>((t, start, cue, _) {
    final ms = cue.calm ? 160.0 : _riseOutMs;
    final delay = cue.calm ? 0.0 : cue.place * _riseStaggerMs * 0.5;
    if (t >= delay + ms + 1) return null;
    final u = ((t - delay) / ms).clamp(0.0, 1.0);
    if (cue.calm) return {'opacity': 1 - u};
    final from = start.pose['y'] ?? 0;
    return {'y': from - 22 * u * u, 'opacity': 1 - u};
  }, name: 'rise out'),
  // The new letters start as the old ones are most of the way out.
  outMs: (count, {bool calm = false}) =>
      calm ? 0 : _riseOutMs * 0.6 + count * _riseStaggerMs * 0.5 * 0.4,
);

/// Letters only fade in and out, a little apart.
final LetterMoves fadeLetters = (
  from: ({bool calm = false}) => const {'opacity': 0},
  letterIn: Move<LetterCue>((t, _, cue, _) {
    t -= cue.delay;
    final delay = cue.calm ? 0.0 : cue.place * 20.0;
    const ms = 200.0;
    if (t >= delay + ms + 1) return null;
    return {'opacity': ((t - delay) / ms).clamp(0.0, 1.0)};
  }, name: 'fade in'),
  letterOut: Move<LetterCue>((t, start, cue, _) {
    const ms = 160.0;
    if (t >= ms + 1) return null;
    final from = start.pose['opacity'] ?? 1;
    return {'opacity': from * (1 - (t / ms).clamp(0.0, 1.0))};
  }, name: 'fade out'),
  outMs: (count, {bool calm = false}) => calm ? 0 : 120,
);

/// A type-writer: each letter appears at once, a beat after the one before it, and old ones go
/// at once.
final LetterMoves typewriterLetters = (
  from: ({bool calm = false}) => const {'opacity': 0},
  letterIn: Move<LetterCue>((t, _, cue, _) {
    t -= cue.delay;
    final at = cue.calm ? 0.0 : cue.place * 45.0;
    if (t >= at + 41) return null;
    return {'opacity': t >= at ? 1 : 0};
  }, name: 'type in'),
  letterOut: Move<LetterCue>(
    (t, _, _, _) => t >= 1 ? null : const {'opacity': 0},
    name: 'type out',
  ),
  outMs: (count, {bool calm = false}) => 0,
);
