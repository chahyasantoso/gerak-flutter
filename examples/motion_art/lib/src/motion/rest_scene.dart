import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';

import 'actor.dart';
import 'cast.dart';
import 'scene.dart';

const _y = -20.0;
const _ringRadius = 156.0;
const _ripples = [232.0, 330.0, 470.0];
const _settleMs = 760.0;
const _breath = 'breath';

/// When the first number is on the ball, just before it lands.
const _firstNumberMs = _settleMs * .8;
const _numberOut = EaseToParams(to: {'scale': 1.5, 'opacity': 0}, ms: 200);

/// Rest: everything breathes slowly, and the line, curled into a ring, runs out with the time.
final class RestScene<N> implements ArtScene {
  final Cast<N> _cast;
  final SceneLayer<N> _layer;
  final List<Element<N>> _numbers = [];

  /// What runs on the ball and the line until the rest ends, some of it from a little later on.
  late final List<Pending> _untilOver;

  RestScene(this._cast, {required int seconds})
    : _layer = _cast.open(Ground.rest, delay: groundDelay) {
    final now = _cast.now;
    for (final (i, radius) in _ripples.indexed) {
      _layer.make('ripple $i', RippleActor(i), 9.0 - i, const {
          'x': 0,
          'y': _y,
          'r': 0,
        })
        ..run(
          springTo,
          SpringToParams(to: {'r': radius}, stiffness: 46, damping: 11),
          at: now + 520 + i * 110,
        )
        ..run(
          oscillate,
          OscillateParams(by: {'r': 12.0 + 8 * i}, ms: 4600, phase: -.07 * i),
          lane: _breath,
          at: now + _settleMs,
        );
    }

    _cast.ball
      ..run(
        arc,
        const ArcParams(
          to: {'x': 0, 'y': _y, 'r': 98},
          ms: _settleMs,
          height: 120,
        ),
      )
      ..run(
        springTo,
        const SpringToParams(
          to: {'squash': 0, 'lean': 0},
          stiffness: 120,
          damping: 11,
        ),
      );
    _cast.line.run(
      springTo,
      const SpringToParams(
        to: {
          'x': 0,
          'y': _y - _ringRadius,
          'rotate': 360,
          'length': 2 * math.pi * _ringRadius,
          'span': 2 * math.pi * _ringRadius,
          'width': 13,
          'curl': 1,
          'sag': 0,
          'wave': 0,
          'drain': 0,
        },
        wrap: {'rotate': 360},
        stiffness: 62,
        damping: 13,
      ),
    );
    _untilOver = [
      _cast.ball.run(
        oscillate,
        const OscillateParams(by: {'r': 6}, ms: 4600),
        lane: _breath,
        at: now + _settleMs,
      ),
      Pending([
        _cast.line.run(
          easeTo,
          EaseToParams(
            to: const {'drain': 1},
            ms: seconds * 1000 - _settleMs,
            ease: Eases.linear,
          ),
          at: now + _settleMs,
        ),
      ]),
    ];
    for (var gone = 0; gone < seconds; gone++) {
      _number(seconds - gone, at: now + _firstNumberMs + gone * 1000);
    }
  }

  /// Shows [seconds] on the ball at clock time [at], for a second.
  void _number(int seconds, {required double at}) => _numbers.add(
    _layer.make(
        'seconds $seconds',
        NumberActor(seconds, Ground.rest),
        _aboveBall,
        const {'x': 0, 'y': _y, 'scale': .5, 'opacity': 0},
      )
      ..run(
        springTo,
        const SpringToParams(
          to: {'scale': 1, 'opacity': 1},
          stiffness: 260,
          damping: 18,
        ),
        at: at,
      )
      ..run(easeTo, _numberOut, at: at + 1000),
  );

  @override
  void leave() {
    for (final number in _numbers) {
      number
        ..stop()
        ..run(easeTo, _numberOut);
    }
    for (final pending in _untilOver) {
      pending.cancel();
    }
    _cast.ball.release(_breath, ms: 200);
    _layer.close(ms: groundDelay + washCovers);
  }
}

/// The seconds stand on the ball, the only thing of a scene's own that is in front of it.
const _aboveBall = 2e6;
