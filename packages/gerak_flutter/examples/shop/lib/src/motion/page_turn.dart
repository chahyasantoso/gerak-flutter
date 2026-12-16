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

/// Where a page's headline starts as its page comes to the middle: below its mask, unseen.
const Pose headlineBelow = {'y': 40, 'opacity': 0};

/// The page comes to the middle at [now]: its [headline] jumps below its mask, then rises from
/// behind it and eases out slowly, with no bounce.
void turnIn<N>(Element<N> headline, double now) {
  const delay = 60.0, ms = 640.0;
  final rest = {for (final key in headlineBelow.keys) key: identity(key)};
  headline
    ..cut()
    ..run(
      keyframes,
      KeyframesParams(
        stops: [
          const Keyframe(at: 0, to: headlineBelow),
          const Keyframe(at: delay, to: headlineBelow),
          Keyframe(at: delay + ms, to: rest, ease: Eases.cubicOut),
        ],
      ),
      at: now,
    );
}
