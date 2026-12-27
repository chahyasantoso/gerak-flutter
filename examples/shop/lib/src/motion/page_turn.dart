import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';

/// How far a toy page's headline drifts against the scroll, in px for each page it is from the
/// middle: it lags its page, so it slides a little against the turning shelf.
const headlineDrift = 26.0;

/// How faint a toy page one page from the middle is, as its opacity: the next page shows at the
/// edge, as the next page of a magazine does.
const sidePageOpacity = 0.2;

/// How strong a gray letter of a headline is, as a share of a black one's opacity.
const grayLetterOpacity = 0.3;

/// The x of a toy page's headline at the carousel's page `t`, run on that page as a value; its
/// params are the page the card is on.
final driftAgainst = Move<double>(
  (t, start, page, world) => {'x': (t - page) * headlineDrift},
  name: 'driftAgainst',
);

/// How much of a toy page shows at the carousel's page `t`, as the pose key `beside`: all of it in
/// the middle, [sidePageOpacity] one page away. Run on that page as a value; its params are the page
/// the card is on. It is apart from the card's `opacity`, as the headline does not fade by it.
final fadeBeside = Move<double>((t, start, page, world) {
  final away = (t - page).abs().clamp(0.0, 1.0);
  return {'beside': 1 - (1 - sidePageOpacity) * away};
}, name: 'fadeBeside');

/// How the wave through a headline's letters follows the carousel: a little after the finger, so it
/// is still seen on a quick swipe.
const waveSpring = SpringOptions(stiffness: 40, damping: 13);

/// How many pages a headline's page is from the middle at the carousel's page `t`, negative to
/// the right of it, as the pose key `away`. Run on that page as a value; its params are the page
/// the card is on. [inkedLetters] makes the headline's black letters of it.
final awayFrom = Move<double>(
  (t, start, page, world) => {'away': t - page},
  name: 'awayFrom',
);

/// The letters of a headline [count] letters long that are black, from `from` up to but not
/// including `to`, when its page is [away] pages from the middle; the others are gray.
///
/// They change one at a time and at once, with no fade: each a step of the swipe after the last.
/// They turn black as the page comes in, and gray as it leaves, the letter that goes first being
/// the first to change. All are black in the middle, and gray one page away.
({int from, int to}) inkedLetters(int count, double away) {
  const still = 0.05, spread = 0.8;
  final gray = ((away.abs() - still) / spread).clamp(0.0, 1.0);
  final black = (count * (1 - gray)).round();
  return away < 0 ? (from: 0, to: black) : (from: count - black, to: count);
}
