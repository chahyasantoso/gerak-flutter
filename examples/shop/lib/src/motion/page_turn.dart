import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';

/// How far a toy page's headline drifts against the scroll, in px for each page it is from the
/// middle: it lags its page, so it slides a little against the turning shelf.
const headlineDrift = 26.0;

/// How faint a toy page one page from the middle is, as its opacity: the next page shows at the
/// edge, as the next page of a magazine does.
const sidePageOpacity = 0.2;

/// The x of a toy page's headline at the carousel's page `t`, run on that page as a value; its
/// params are the page the card is on.
final driftAgainst = Move<double>(
  (t, start, page, world) => {'x': (t - page) * headlineDrift},
  name: 'driftAgainst',
);

/// The opacity of a toy page at the carousel's page `t`: whole in the middle, [sidePageOpacity]
/// one page away. Run on that page as a value; its params are the page the card is on.
final fadeBeside = Move<double>((t, start, page, world) {
  final away = (t - page).abs().clamp(0.0, 1.0);
  return {'opacity': 1 - (1 - sidePageOpacity) * away};
}, name: 'fadeBeside');

/// How the wave of weight through a headline follows the carousel: a little after the finger, so
/// it is still seen on a quick swipe, and together with the shelf's turn.
const waveSpring = SpringOptions(stiffness: 40, damping: 13);

/// How many pages a headline's page is from the middle at the carousel's page `t`, negative to
/// the right of it, as the pose key `away`. Run on that page as a value; its params are the page
/// the card is on. [letterBoldness] makes each letter's weight of it.
final awayFrom = Move<double>(
  (t, start, page, world) => {'away': t - page},
  name: 'awayFrom',
);

/// How bold letter [index] of [count] is in the headline of a page [away] pages from the middle:
/// 0 light, 1 bold.
///
/// The letters turn bold one after another as the page comes in, and light one after another as it
/// leaves, the letter that goes first being the first to change. All are bold in the middle, and
/// light one page away.
double letterBoldness(int index, int count, double away) {
  // Each letter takes [ramp] of a page to change. The first starts [still] from the middle, the
  // last [spread] later.
  const still = 0.02, spread = 0.55, ramp = 0.35;
  final along = count < 2 ? 0.0 : index / (count - 1);
  final order = away < 0 ? 1 - along : along;
  final light = ((away.abs() - still - spread * order) / ramp).clamp(0.0, 1.0);
  return 1 - light * light * (3 - 2 * light);
}
