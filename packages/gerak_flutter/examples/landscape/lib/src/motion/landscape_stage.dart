import 'package:flutter/foundation.dart';
import 'package:gerak/moves.dart';
import 'package:gerak_flutter/gerak_flutter.dart';

import '../domain/landscape_effect.dart';
import '../domain/scenery.dart';
import 'landscape_motion.dart';
import 'loop_moves.dart';
import 'stoppable_clock.dart';

/// One moving part: its node, which the UI draws, and its element, which the engine moves.
final class Part {
  final GerakNode node;
  final GerakElement<Object> element;

  Part(this.node, this.element);
}

/// A water ring on the lake: where it started, in the lake's own pixels, and its part.
final class RingPart {
  final double x, y;
  final Part part;

  RingPart(this.x, this.y, this.part);
}

/// The water rings showing now. Each ring takes itself out when its exit ends.
final class Rings extends ChangeNotifier {
  final List<RingPart> _rings = [];

  List<RingPart> get all => List.unmodifiable(_rings);

  void _add(RingPart ring) {
    _rings.add(ring);
    notifyListeners();
  }

  void _drop(GerakNode node) {
    _rings.removeWhere((ring) => ring.part.node == node);
    notifyListeners();
  }
}

/// The scene's motion. Every looping part runs a move that is pure in time with periods dividing
/// the 12 s loop, so the scene loops with no seam. On top: springs that shift the far layers
/// against the pointer, rings that grow on the lake and take themselves out, and gust impulses on
/// `add` lanes that always spring back to rest, however fast the taps come.
final class LandscapeStage implements LandscapeMotion {
  final StoppableClock _clock;

  /// Whether the platform asks for less motion: then the scene is drawn once at the loop's start
  /// and holds still.
  final bool reduced;

  final Scenery scenery;
  final WidgetWriter _writer = WidgetWriter();
  late final Engine<Object> _engine;

  late final List<Part> stars = [
    for (final (i, star) in scenery.stars.indexed)
      _part('star $i', {'opacity': star.base}),
  ];
  late final Part sun = _part('sun', const {'y': 0, 'scale': 1});
  late final List<Part> clouds = [
    for (final (i, cloud) in scenery.clouds.indexed)
      _part('cloud $i', {
        'x': 0,
        'y': 0,
        'scale': cloud.scale,
        'opacity': cloud.opacity,
      }),
  ];
  late final List<Part> ridges = [
    for (var i = 0; i < scenery.ridges.length; i++)
      _part('ridge $i', const {'x': 0, 'y': 0}),
  ];

  /// One mist band for each ridge that has one, in ridge order.
  late final List<Part?> mists = [
    for (final (i, ridge) in scenery.ridges.indexed)
      ridge.mist == null
          ? null
          : _part('mist $i', const {'x': 0, 'y': 0, 'opacity': 0.75}),
  ];
  late final Part landmarks = _part('landmarks', const {'x': 0, 'y': 0});
  late final Part glow = _part('lake glow', const {
    'scaleX': 1,
    'opacity': 0.9,
  });
  late final Part reflection = _part('reflection', const {
    'x': 0,
    'opacity': 0.7,
  });
  late final List<Part> ripples = [
    for (final (i, ripple) in scenery.ripples.indexed)
      _part('ripple $i', {'x': 0, 'opacity': ripple.baseOpacity}),
  ];
  late final List<Part> bamboo = [
    for (var i = 0; i < scenery.bamboo.length; i++)
      _part('bamboo $i', const {'rotate': 0}),
  ];
  late final Part bike = _part('bike', const {'x': 0, 'y': 0, 'rotate': 0});
  late final Part backWheel = _part('back wheel', const {'rotate': 0});
  late final Part frontWheel = _part('front wheel', const {'rotate': 0});
  late final Part crank = _part('crank', const {'rotate': 0});
  late final Part pelican = _part('pelican', const {'y': 0, 'rotate': 0});
  late final List<Part> birds = [
    for (final (i, bird) in scenery.birds.indexed)
      _part('bird $i', {'x': 0, 'y': 0, 'scaleY': 1, 'scale': bird.scale}),
  ];
  late final List<Part> petals = [
    for (final (i, petal) in scenery.petals.indexed)
      _part('petal $i', {'x': 0, 'y': 0, 'rotate': 0, 'scale': petal.scale}),
  ];
  late final List<Part> lanterns = [
    for (final (i, lantern) in scenery.lanterns.indexed)
      _part('lantern $i', {'rotate': 0, 'scale': lantern.scale}),
  ];

  /// The water rings showing now.
  final Rings rings = Rings();

  /// The parts that shift against the pointer, each with how far: far ridges barely, near ones more.
  late final List<(Part, double)> _parallax = [
    for (final (i, ridge) in scenery.ridges.indexed) ...[
      (ridges[i], ridge.depth),
      if (ridge.mist case final mist?) (mists[i]!, mist.depth),
    ],
    (landmarks, 0.62),
  ];

  var _ringCount = 0;

  LandscapeStage({required Clock clock, this.reduced = false, Scenery? scenery})
    : _clock = StoppableClock(clock),
      scenery = scenery ?? Scenery() {
    _engine = createEngine(clock: _clock, writer: _writer);
    _runLoops();
    // Draws now, so the first frame already shows each part at its spot.
    _engine.draw();
    if (reduced) _clock.stop();
  }

  Part _part(String name, Pose rest) {
    final node = GerakNode(name: name);
    return Part(node, _engine.element(node, rest));
  }

  /// The engine, for tests and tools that read poses.
  Engine<Object> get engine => _engine;

  void _runLoops() {
    for (final (i, star) in scenery.stars.indexed) {
      stars[i].element.run(twinkle, (
        base: star.base,
        amp: star.amp,
        period: star.period,
        phase: star.phase,
      ));
    }
    sun.element.run(sunPulse, null);
    glow.element.run(glowPulse, null);
    for (final (i, cloud) in scenery.clouds.indexed) {
      clouds[i].element.run(cloudLoop, (
        baseX: cloud.baseX,
        span: 1660.0,
        cycles: cloud.cycles,
        ampY: cloud.ampY,
        periodY: cloud.periodY,
        phase: cloud.phase,
      ));
    }
    for (final (i, ridge) in scenery.ridges.indexed) {
      if (ridge.mist case final mist?) {
        mists[i]!.element.run(mistSway, (
          ampX: mist.ampX,
          ampY: 3.0,
          phase: mist.phase,
        ));
      }
    }
    reflection.element.run(shimmer, (
      ampX: 4.0,
      baseOpacity: 0.55,
      period: 2400.0,
      phase: 0.5,
    ));
    for (final (i, ripple) in scenery.ripples.indexed) {
      ripples[i].element.run(shimmer, (
        ampX: ripple.ampX,
        baseOpacity: ripple.baseOpacity,
        period: ripple.period,
        phase: ripple.phase,
      ));
    }
    for (final (i, stalk) in scenery.bamboo.indexed) {
      bamboo[i].element
        ..lane('gust', mode: LaneMode.add)
        ..run(sway, (amp: stalk.amp, period: stalk.period, phase: stalk.phase));
    }
    bike.element
      ..lane('gust', mode: LaneMode.add)
      ..run(bikeCruise, (span: 1580.0));
    backWheel.element.run(spinLoop, (turns: 8.0));
    frontWheel.element.run(spinLoop, (turns: 8.0));
    crank.element.run(spinLoop, (turns: 6.0));
    pelican.element.run(pedal, null);
    for (final (i, bird) in scenery.birds.indexed) {
      birds[i].element
        ..lane('gust', mode: LaneMode.add)
        ..run(birdLoop, (
          baseX: bird.baseX,
          span: 1640.0,
          ampY: bird.ampY,
          flapPeriod: 500.0,
          phase: bird.phase,
        ));
    }
    for (final (i, petal) in scenery.petals.indexed) {
      petals[i].element.run(petalLoop, (
        baseX: petal.baseX,
        baseY: petal.baseY,
        spanX: 1400.0,
        spanY: 780.0,
        cyclesX: 1.0,
        cyclesY: petal.cyclesY,
        ampX: petal.ampX,
        period: petal.period,
        spin: petal.spin,
        phase: petal.phase,
      ));
    }
    for (final (i, lantern) in scenery.lanterns.indexed) {
      lanterns[i].element
        ..lane('gust', mode: LaneMode.add)
        ..run(sway, (amp: 3.5, period: lantern.period, phase: lantern.phase));
    }
  }

  @override
  void play(LandscapeEffect effect) {
    if (reduced) return;
    switch (effect) {
      case Parallax(:final nx, :final ny):
        for (final (part, depth) in _parallax) {
          part.element.run(
            springTo,
            SpringToParams(
              to: {'x': -nx * 28 * depth, 'y': -ny * 10 * depth},
              stiffness: 70.0,
              damping: 18.0,
            ),
          );
        }
      case Ring(:final x, :final y, :final size):
        final node = GerakNode(
          name: 'ring ${_ringCount++}',
          onRemoved: rings._drop,
        );
        final part = Part(
          node,
          _engine.element(node, {'scale': 0.15 * size, 'opacity': 0.85}),
        );
        rings._add(RingPart(x, y, part));
        part.element.removeWith(waterRing, (maxScale: 1.9 * size, ms: 1050.0));
      case Gust():
        final now = _clock.now();
        for (final (i, stalk) in scenery.bamboo.indexed) {
          bamboo[i].element.run(
            impulse,
            (
              speed: const <String, double>{'rotate': 24},
              stiffness: 90.0,
              damping: 8.0,
            ),
            lane: 'gust',
            // The wind sweeps across from the left.
            at: now + stalk.x * 0.25,
          );
        }
        for (final lantern in lanterns) {
          lantern.element.run(
            impulse,
            (
              speed: const <String, double>{'rotate': 45},
              stiffness: 80.0,
              damping: 7.0,
            ),
            lane: 'gust',
            at: now,
          );
        }
        for (final bird in birds) {
          bird.element.run(
            impulse,
            (
              speed: const <String, double>{'y': -70},
              stiffness: 80.0,
              damping: 10.0,
            ),
            lane: 'gust',
            at: now + 120,
          );
        }
        bike.element.run(
          impulse,
          (
            speed: const <String, double>{'y': -150, 'rotate': -65},
            stiffness: 150.0,
            damping: 12.0,
          ),
          lane: 'gust',
          at: now,
        );
    }
  }

  /// Stops the clock, so nothing is drawn after the widgets are gone.
  void dispose() {
    _clock.stop();
    rings.dispose();
  }
}
