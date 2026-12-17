// Motions for the motion check's tests, each a small scene with one fault or none.
import 'dart:math' as math;

import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';

EaseToParams _linearTo(Pose to, double ms) =>
    EaseToParams(to: to, ms: ms, ease: Eases.linear);

/// A plain move with no params: the pose [fn] gives at the run's own time.
Move<Object?> _at(Pose Function(double t) fn) =>
    Move<Object?>((t, start, params, world) => fn(t));

MotionInputs closedForm<N>(MotionScene<N> scene) {
  final e = scene.engine;
  final first = e.element(scene.node('box'), {'x': 0.0});
  e.element(scene.node('box'), {'x': 10.0});
  return {
    'go': () => first.run(easeTo, _linearTo({'x': 100}, 1000)),
  };
}

MotionInputs slotClean<N>(MotionScene<N> scene) {
  var nextSlot = 0;
  return {
    'add': (double ms) {
      final slot = nextSlot;
      nextSlot += 1;
      final item = scene.engine.element(scene.node('item'), {'x': 0.0});
      item.run(easeTo, _linearTo({'x': (slot + 1) * 100.0}, ms));
    },
  };
}

MotionInputs slotLanding<N>(MotionScene<N> scene) {
  final e = scene.engine;
  var nextSlot = 0;
  return {
    'add': (double ms) {
      final item = e.element(scene.node('item'), {'x': 0.0});
      final end = e.time().current + ms;
      item.run(easeTo, _linearTo({'x': 50}, ms));
      late final void Function() stop;
      stop = e.cross(e.time(), end, (_) {
        stop();
        final slot = nextSlot;
        nextSlot += 1;
        item.run(easeTo, _linearTo({'x': (slot + 1) * 100.0}, 200));
      });
    },
  };
}

MotionInputs randomBug<N>(MotionScene<N> scene) {
  final box = scene.engine.element(scene.node('box'), {'x': 0.0});
  final random = math.Random();
  return {
    'go': () =>
        box.run(easeTo, _linearTo({'x': 100 + random.nextDouble() * 50}, 300)),
  };
}

final _wallClock = Stopwatch()..start();

MotionInputs wallClockBug<N>(MotionScene<N> scene) {
  final box = scene.engine.element(scene.node('box'), {'x': 0.0});
  return {
    'go': () => box.run(
      easeTo,
      _linearTo({
        'x': (_wallClock.elapsedTicks % 100000).toDouble() / 10 + 1,
      }, 300),
    ),
  };
}

MotionInputs frameCounterBug<N>(MotionScene<N> scene) {
  final e = scene.engine;
  final box = e.element(scene.node('box'), {'x': 0.0});
  final counter = e.value(0);
  box.run(_at((t) => {'x': t * 10}), null, time: counter);
  return {
    'go': () {
      final end = e.time().current + 200;
      late final void Function() stop;
      stop = e.watch(e.time(), (now) {
        if (now <= end) {
          counter.set(counter.current + 1);
        } else {
          stop();
        }
      });
    },
  };
}

MotionInputs throwingInput<N>(MotionScene<N> scene) {
  scene.engine.element(scene.node('box'), {'x': 0.0});
  return {'boom': () => throw StateError('kaboom')};
}

MotionInputs endless<N>(MotionScene<N> scene) {
  final e = scene.engine;
  final box = e.element(scene.node('box'), {'x': 0.0});
  final dot = e.element(scene.node('dot'), {'x': 0.0});
  return {
    'start': () =>
        box.run(oscillate, const OscillateParams(by: {'x': 20}, ms: 500)),
    'nudge': () => dot.run(springTo, const SpringToParams(to: {'x': 10})),
  };
}

MotionInputs snaps<N>(MotionScene<N> scene) {
  final e = scene.engine;
  final hidden = e.element(scene.node('hidden'), {'x': 0.0, 'opacity': 0.0});
  final visible = e.element(scene.node('visible'), {'x': 0.0, 'opacity': 1.0});
  final stepped = e.element(scene.node('stepped'), {'z': 0.0});
  final spinner = e.element(scene.node('spinner'), {'rotate': 175.0});
  return {
    'hiddenSnap': () => hidden.run(easeTo, _linearTo({'x': 500}, 1)),
    'visibleSnap': () => visible.run(easeTo, _linearTo({'x': 500}, 1)),
    'stepSnap': () => stepped.run(easeTo, _linearTo({'z': 10}, 1)),
    'wrapRotate': () => spinner.run(easeTo, _linearTo({'rotate': 185}, 200)),
    'snapRotate': () => spinner.run(easeTo, _linearTo({'rotate': 275}, 1)),
  };
}

MotionInputs steppedKite<N>(MotionScene<N> scene) {
  final kite = scene.engine.element(scene.node('kite'), {'x': 0.0, 'y': 0.0});
  return {
    'start': () => kite.run(
      stepped(oscillate, fps: 8),
      const OscillateParams(by: {'y': 40}, ms: 1000),
    ),
    'offGridJumpY': () =>
        kite.run(easeTo, _linearTo({'y': 200}, 1), lane: 'jolt'),
    'gridJumpX': () =>
        kite.run(easeTo, _linearTo({'x': 200}, 1), lane: 'xJolt'),
  };
}

MotionInputs jumpCut<N>(MotionScene<N> scene) {
  final e = scene.engine;
  final scroll = e.value(0);
  final smoothed = e.smooth(scroll);
  final slider = e.element(scene.node('slider'), {'x': 0.0});
  final bystander = e.element(scene.node('bystander'), {'x': 0.0});
  final cutter = e.element(scene.node('cutter'), {'x': 0.0});
  slider.run(_at((t) => {'x': t}), null, time: smoothed);
  return {
    'jumpSlider': () => scroll.set(500, jump: true),
    'jumpBoth': () {
      scroll.set(500, jump: true);
      bystander.run(_at((_) => {'x': 500}), null);
    },
    'cutElement': () {
      cutter.cut();
      cutter.run(_at((_) => {'x': 500}), null);
    },
  };
}

MotionInputs derivedStepped<N>(MotionScene<N> scene) {
  final e = scene.engine;
  final base8 = e.element(scene.node('base8'), {'x': 0.0, 'y': 0.0});
  final base12 = e.element(scene.node('base12'), {'x': 0.0, 'y': 0.0});
  final child = e.derive(scene.node('child'), [base8], (p) {
    return {'x': p[0]['x'] ?? 0, 'y': (p[0]['y'] ?? 0) + 10};
  });
  e.derive(scene.node('grand'), [child], (p) {
    return {'x': p[0]['x'] ?? 0, 'y': (p[0]['y'] ?? 0) + 20};
  });
  e.derive(scene.node('mixed'), [base8, base12], (p) {
    return {
      'x': (p[0]['x'] ?? 0) + (p[1]['x'] ?? 0),
      'y': (p[0]['y'] ?? 0) + (p[1]['y'] ?? 0),
    };
  });
  final smooth = e.element(scene.node('smooth'), {'x': 0.0});
  e.derive(scene.node('flip'), [smooth], (p) {
    return {'x': (p[0]['x'] ?? 0) > 50 ? 100.0 : 0.0};
  });
  final switcher = e.element(scene.node('switcher'), {'x': 0.0});
  e.derive(scene.node('follow'), [
    switcher,
  ], (p) => {'x': (p[0]['x'] ?? 0) * 2});
  e.derive(scene.node('pair'), [base8, base12, smooth], (p) {
    return {'x': (p[1]['x'] ?? 0) + (p[2]['x'] ?? 0), 'y': p[0]['y'] ?? 0};
  });

  void start8() => base8.run(
    stepped(oscillate, fps: 8),
    const OscillateParams(by: {'y': 40}, ms: 1000),
  );
  void start12() => base12.run(
    stepped(oscillate, fps: 12),
    const OscillateParams(by: {'x': 40}, ms: 1000),
  );
  void smoothRun() => smooth.run(easeTo, _linearTo({'x': 100}, 1000));

  return {
    'start8': start8,
    'startBoth': () {
      start8();
      start12();
    },
    'flipSmooth': smoothRun,
    'switchInput': () => switcher.run(easeTo, _linearTo({'x': 100}, 1)),
    'pairRun': () {
      start8();
      start12();
      smoothRun();
    },
    'offGridJumpChild': () {
      child.lane('jolt', mode: LaneMode.replace, order: 2);
      child.run(easeTo, _linearTo({'y': 200}, 1), lane: 'jolt');
    },
  };
}

MotionInputs pillKick<N>(MotionScene<N> scene) {
  final pill = scene.engine.element(scene.node('pill'), {'x': 0.0, 'y': 0.0});
  pill.lane('tap', mode: LaneMode.add);
  return {
    'tap': () =>
        pill.run(kick, const KickParams(speed: {'scale': 2.4}), lane: 'tap'),
  };
}
