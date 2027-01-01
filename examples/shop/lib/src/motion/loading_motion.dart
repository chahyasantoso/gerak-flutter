import 'package:gerak/gerak.dart';
import 'package:gerak/moves.dart';
import 'package:gerak/tools.dart';

/// How soon after one bulb lights the next may, in ms: they light one by one, however quickly the
/// models come.
const bulbGapMs = 120;

/// How long the bulbs twinkle and the sack hops before the page lifts away, and how long the lift
/// takes, in ms.
const twinkleMs = 620;
const liftMs = 640;

/// How long the page takes to fade instead, in ms: with reduced motion, or when the 3D view cannot
/// start.
const loadingFadeMs = 320;

/// The loading page's inputs, typed: the page calls them as functions, and [inputs] lists them
/// by name for a check script.
final class LoadingInputs {
  /// Bulb `which` lights, with a pop.
  final Input<int> light;

  /// Everything is in: the bulbs twinkle and the sack hops, then the page lifts `lift` px up.
  final Input<double> done;

  /// The page fades.
  final Input0 fade;

  /// The page is gone: its elements go too.
  final Input0 gone;

  LoadingInputs({
    required this.light,
    required this.done,
    required this.fade,
    required this.gone,
  });

  MotionInputs get inputs => inputsOf([light, done, fade, gone]);
}

/// The loading page's motion, for a string of [bulbs] bulbs.
///
/// The nodes:
/// - `loading`: the page, which lifts away up the screen, or fades.
/// - `loading sack`: the gift sack, which hops; its scales are about its foot.
/// - `loading bulb 0` and on: each bulb's light, which comes on.
///
/// The inputs:
/// - `light(which)`: bulb `which` lights, with a pop.
/// - `done(lift)`: everything is in. The bulbs twinkle from first to last and the sack hops; after
///   [twinkleMs] the page dips and lifts `lift` px up, over [liftMs].
/// - `fade()`: the page fades, over [loadingFadeMs].
/// - `gone()`: the page is gone: its elements go too.
///
/// With [calm] (reduced motion) the bulbs only come on, quickly, and nothing else moves: the page
/// fades rather than lift.
LoadingInputs loadingWith<N>(
  MotionScene<N> scene, {
  required int bulbs,
  bool calm = false,
}) {
  final engine = scene.engine;

  Element<N> on(String name, Pose rest) =>
      engine.element(scene.node(name), rest);

  final page = on('loading', const {'y': 0, 'opacity': 1});
  final sack = on('loading sack', const {'y': 0, 'scaleX': 1, 'scaleY': 1});
  final lights = [
    for (var i = 0; i < bulbs; i++)
      on('loading bulb $i', const {'opacity': 0, 'scale': 1})
        ..lane('pop', mode: LaneMode.add),
  ];
  // A bulb popping on: it swells past its size and rings back.
  const pop = KickParams(speed: {'scale': 9}, stiffness: 520, damping: 14);

  return LoadingInputs(
    light: Input('light', (int which) {
      final light = lights[which];
      light.run(
        easeTo,
        EaseToParams(
          to: const {'opacity': 1},
          ms: calm ? 160 : 120,
          ease: Eases.cubicOut,
        ),
      );
      if (!calm) light.run(kick, pop, lane: 'pop');
    }),
    done: Input('done', (double lift) {
      final now = engine.time().current;
      for (final (i, light) in lights.indexed) {
        final at = now + i * 55;
        light
          ..run(
            keyframes,
            const KeyframesParams(
              stops: [
                Keyframe(at: 0, to: {'opacity': 1}),
                Keyframe(at: 110, to: {'opacity': 0.3}),
                Keyframe(at: 220, to: {'opacity': 1}),
                Keyframe(at: 330, to: {'opacity': 0.45}),
                Keyframe(at: 440, to: {'opacity': 1}),
              ],
            ),
            at: at,
          )
          ..run(
            kick,
            const KickParams(speed: {'scale': 5}, stiffness: 520, damping: 14),
            lane: 'pop',
            at: at,
          );
      }
      // It crouches, springs up stretched, lands and squashes, and stands.
      sack.run(
        keyframes,
        KeyframesParams(
          stops: [
            const Keyframe(at: 0, to: {'y': 0, 'scaleX': 1, 'scaleY': 1}),
            Keyframe(
              at: 90,
              to: const {'scaleX': 1.12, 'scaleY': 0.86},
              ease: Eases.quadOut,
            ),
            Keyframe(
              at: 250,
              to: const {'y': -34, 'scaleX': 0.94, 'scaleY': 1.08},
              ease: Eases.cubicOut,
            ),
            Keyframe(
              at: 410,
              to: const {'y': 0, 'scaleX': 1, 'scaleY': 1},
              ease: Eases.cubicIn,
            ),
            Keyframe(
              at: 480,
              to: const {'scaleX': 1.08, 'scaleY': 0.92},
              ease: Eases.quadOut,
            ),
            Keyframe(
              at: 580,
              to: const {'scaleX': 1, 'scaleY': 1},
              ease: Eases.quadInOut,
            ),
          ],
        ),
        at: now + 120,
      );
      page.run(
        keyframes,
        KeyframesParams(
          stops: [
            const Keyframe(at: 0, to: {'y': 0}),
            Keyframe(at: 140, to: const {'y': 16}, ease: Eases.quadOut),
            Keyframe(
              at: liftMs.toDouble(),
              to: {'y': -lift},
              ease: Eases.cubicIn,
            ),
          ],
        ),
        at: now + twinkleMs,
      );
    }),
    fade: Input0(
      'fade',
      () => page.run(
        easeTo,
        EaseToParams(
          to: const {'opacity': 0},
          ms: loadingFadeMs.toDouble(),
          ease: Eases.quadOut,
        ),
      ),
    ),
    gone: Input0('gone', () {
      for (final element in [page, sack, ...lights]) {
        element.remove();
      }
    }),
  );
}
