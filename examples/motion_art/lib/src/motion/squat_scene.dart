import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';

import 'actor.dart';
import 'cast.dart';
import 'scene.dart';

const _floor = 214.0;
const _ballRadius = 66.0;
const _slabs = 3;

/// The numbers of the stack, standing and at the bottom of the squat.
typedef _Stack = ({
  double height,
  double gap,
  double widen,
  double sag,
  double squash,
});

const _Stack _standing = (height: 46, gap: 30, widen: 1, sag: 0, squash: 0);
const _Stack _deep = (height: 31, gap: 3, widen: 1.16, sag: 24, squash: .13);

const _downMs = 780.0;
const _down = SpringOptions(stiffness: 62, damping: 15);
const _drive = SpringOptions(stiffness: 230, damping: 20);
const _ballDrive = SpringOptions(stiffness: 230, damping: 13);

double _ballY(_Stack stack) =>
    _floor +
    stack.sag -
    _slabs * (stack.height + stack.gap) -
    _ballRadius * (1 - stack.squash);

Pose _slabPose(int i, _Stack stack) => {
  'x': 0,
  'y':
      _floor +
      stack.sag -
      (i + 1) * stack.gap -
      i * stack.height -
      stack.height / 2,
  'w': (268 - i * 52) * stack.widen,
  'h': stack.height,
  'rotate': 0,
};

/// The squat: the ball is a weight on a stack of slabs, which sinks under it and drives it up.
final class SquatScene<N> implements ExerciseScene {
  final Cast<N> _cast;
  final SceneLayer<N> _layer;
  final List<Element<N>> _stack = [];
  late final Element<N> _ground;
  late final RepCounter<N> _counter;
  List<Pending> _ahead = const [];

  SquatScene(this._cast)
    : _layer = _cast.open(Ground.squat, delay: groundDelay) {
    final now = _cast.now;
    _counter = RepCounter(
      _cast,
      _layer,
      place: const {'x': 0, 'y': -168, 'scale': 1, 'opacity': 1},
      from: const {'x': 0, 'y': 720, 'scale': 1, 'opacity': 1},
      to: const {'x': 0, 'y': -1000, 'scale': 1, 'opacity': 1},
    )..show(0, at: now + 600);

    _ground =
        _layer.make('floor', const FloorActor(), 5, const {'y': 900, 'sag': 0})
          ..run(
            springTo,
            const SpringToParams(to: {'y': _floor}, stiffness: 90, damping: 18),
            at: now + 460,
          );
    for (var i = 0; i < _slabs; i++) {
      final standing = _slabPose(i, _standing);
      _stack.add(
        _layer.make('slab $i', SlabActor(i), 10.0 + i, {
          ...standing,
          'y': 760,
          'rotate': i.isEven ? 14 : -14,
        })..run(
          springTo,
          SpringToParams(to: standing, stiffness: 190, damping: 21),
          at: now + 170 + i * 70,
        ),
      );
    }

    _cast.ball.run(
      arc,
      ArcParams(
        to: {'x': 0, 'y': _ballY(_standing), 'r': _ballRadius},
        ms: 860,
        height: 190,
      ),
    );
    _cast.ball.run(springTo, const SpringToParams(to: {'lean': 0}));
    _cast.line.run(
      springTo,
      const SpringToParams(
        to: {
          'x': 900,
          'y': _floor,
          'rotate': 180,
          'length': 1800,
          'span': 1800,
          'width': 9,
          'curl': 0,
          'drain': 0,
          'sag': 0,
        },
        wrap: {'rotate': 360},
        stiffness: 80,
        damping: 17,
      ),
    );
    _land(now + 860);
  }

  /// The ball's weight arrives on the stack at clock time [at].
  void _land(double at) {
    KickParams knock(Pose speed, Pose rest) =>
        KickParams(speed: speed, rest: rest, stiffness: 260, damping: 17);
    _ahead = [
      _cast.ball.run(
        kick,
        knock(
          const {'y': 330, 'squash': 2.4},
          {'y': _ballY(_standing), 'squash': 0},
        ),
        at: at,
      ),
      Pending([
        for (final (i, slab) in _stack.indexed)
          slab.run(
            kick,
            knock(const {'y': 330}, {'y': _slabPose(i, _standing)['y']!}),
            at: at,
          ),
        for (final floor in [_cast.line, _ground])
          floor.run(kick, knock(const {'sag': 260}, const {'sag': 0}), at: at),
      ]),
    ];
  }

  @override
  void rep(int count) {
    for (final pending in _ahead) {
      pending.cancel();
    }
    final now = _cast.now;
    final up = now + _downMs;
    _pose(_deep, _down, ball: _down, at: now);
    _ahead = _pose(_standing, _drive, ball: _ballDrive, at: up);
    _counter.show(count, at: up);
  }

  /// Springs the ball, the stack and the floor to [stack], from clock time [at].
  List<Pending> _pose(
    _Stack stack,
    SpringOptions spring, {
    required SpringOptions ball,
    required double at,
  }) => [
    _cast.ball.run(
      springTo,
      SpringToParams(
        to: {
          'x': 0,
          'y': _ballY(stack),
          'r': _ballRadius,
          'squash': stack.squash,
        },
        spring: ball,
      ),
      at: at,
    ),
    Pending([
      for (final (i, slab) in _stack.indexed)
        slab.run(
          springTo,
          SpringToParams(to: _slabPose(i, stack), spring: spring),
          at: at,
        ),
      for (final floor in [_cast.line, _ground])
        floor.run(
          springTo,
          SpringToParams(to: {'sag': stack.sag}, spring: spring),
          at: at,
        ),
    ]),
  ];

  @override
  void leave() {
    final now = _cast.now;
    for (final pending in _ahead) {
      pending.cancel();
    }
    // The ball pushes off, and the slabs topple under it.
    for (final (i, slab) in _stack.indexed) {
      slab.removeWith(
        throwOut,
        ThrowOutParams(
          vx: i.isEven ? 150 : -170,
          vy: 160,
          ms: 1300,
          gravity: 2300,
          spin: i.isEven ? 60 : -75,
          fade: false,
        ),
        at: now + (_slabs - 1 - i) * 50,
      );
    }
    _ground.removeWith(
      easeTo,
      const EaseToParams(to: {'y': 900}, ms: 560, ease: Eases.cubicIn),
      at: now + 120,
    );
    _layer.close(ms: groundDelay + washCovers);
  }
}
