import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';

import 'actor.dart';
import 'cast.dart';
import 'scene.dart';
import 'tether.dart';

const _reach = {'x': -40.0, 'y': 46.0, 'r': 58.0, 'squash': 0.0};
const _pulled = {'x': 78.0, 'y': -66.0, 'r': 90.0, 'squash': 0.0};

/// The way the pull goes, in degrees: from the anchors, low on the left, up to the right.
const _pullAngle = -43.0;

/// Where the line is fixed, how far that is from the ball at rest, and how far apart the bands
/// beside it are fixed.
const _anchorX = -430.0;
const _anchorY = 420.0;
const _slack = 540.0;
const _gapX = 62.0;
const _gapY = 74.0;

/// The bands beside the line, by their place from it: negative is above.
const _sides = [-2, -1, 1, 2];

const _holdMs = 520.0;
const _pull = SpringOptions(stiffness: 210, damping: 19);
const _giveBack = SpringOptions(stiffness: 74, damping: 12);

/// The row: the ball is pulled up and toward you against a fan of bands, which twang when it lets
/// go. The line is the middle band.
final class RowScene<N> implements ExerciseScene {
  final Cast<N> _cast;
  final SceneLayer<N> _layer;
  final Map<int, Element<N>> _bands = {};
  late final RepCounter<N> _counter;
  List<Pending> _ahead = const [];

  RowScene(this._cast) : _layer = _cast.open(Ground.row, delay: groundDelay) {
    final now = _cast.now;
    _counter = RepCounter(
      _cast,
      _layer,
      place: const {'x': 24, 'y': -156, 'scale': 1, 'opacity': 1},
      from: const {'x': -640, 'y': 450, 'scale': 1, 'opacity': 1},
      to: const {'x': 700, 'y': -790, 'scale': 1, 'opacity': 1},
    )..show(0, at: now + 560);

    _cast.ball
      ..run(
        arc,
        ArcParams(
          to: {
            for (final key in const ['x', 'y', 'r']) key: _reach[key]!,
          },
          ms: 700,
          height: 110,
        ),
      )
      ..run(springTo, const SpringToParams(to: {'lean': _pullAngle}));

    _cast.line
      ..run(tether, _tie(0, ms: 760))
      ..run(
        springTo,
        const SpringToParams(
          to: {'curl': 0, 'drain': 0, 'sag': 0},
          stiffness: 60,
          damping: 13,
        ),
      );
    for (final side in _sides) {
      _bands[side] = _layer.make(
        'band $side',
        BandActor(side),
        20.0 - side.abs(),
        const {
          'x': -900,
          'y': 520,
          'rotate': 160,
          'length': 3000,
          'width': 30,
          'span': 1,
          'wave': 0,
        },
      )..run(tether, _tie(side, ms: 620), at: now + 260 + side.abs() * 90);
    }
    _twang(now + 860);
  }

  TetherParams _tie(int side, {required double ms}) => TetherParams(
    target: _cast.ball.element,
    anchorX: _anchorX + side * _gapX,
    anchorY: _anchorY + side * _gapY,
    offset: side * 7,
    width: 40,
    slack: _slack,
    ms: ms,
  );

  @override
  void rep(int count) {
    for (final pending in _ahead) {
      pending.cancel();
    }
    final now = _cast.now;
    _cast.ball
      ..run(springTo, const SpringToParams(to: _pulled, spring: _pull))
      ..run(kick, _stretch(-1.9));
    _counter.show(count, at: now + 60);
    final release = now + _holdMs;
    _ahead = [
      _cast.ball.run(
        springTo,
        const SpringToParams(to: _reach, spring: _giveBack),
        at: release,
      ),
      _twang(release),
    ];
  }

  /// Stretches the ball along the pull for a moment.
  KickParams _stretch(double speed) => KickParams(
    speed: {'squash': speed},
    rest: const {'squash': 0},
    stiffness: 240,
    damping: 15,
  );

  /// Lets every band swing from clock time [at].
  Pending _twang(double at) => Pending([
    for (final (i, band) in [_cast.line, ..._bands.values].indexed)
      band.run(
        kick,
        KickParams(
          speed: {'wave': i.isEven ? 620 : -560},
          rest: const {'wave': 0},
          stiffness: 620,
          damping: 6.5,
        ),
        at: at,
      ),
  ]);

  @override
  void leave() {
    for (final pending in _ahead) {
      pending.cancel();
    }
    // The bands let go of the ball and snap back to where they are fixed.
    for (final MapEntry(key: side, value: band) in _bands.entries) {
      band.removeWith(
        easeTo,
        EaseToParams(
          to: {
            'x': _anchorX - 400 + side * _gapX,
            'y': _anchorY + 390 + side * _gapY,
          },
          ms: 520,
          ease: Eases.cubicIn,
        ),
        at: _cast.now + side.abs() * 45,
      );
    }
    _layer.close(ms: groundDelay + washCovers);
  }
}
