import 'dart:math' as math;

import 'package:gerak/moves.dart' show mix, seeded;

/// The landscape's parts, scattered by seeded random numbers so the scene is the same each run.
/// Plain numbers only: the motion layer moves them and the UI draws them. Each part draws its
/// numbers in the same order as the web version, so the two scenes match.
final class Scenery {
  final List<Star> stars;
  final List<Cloud> clouds;
  final List<Ridge> ridges;
  final List<Ripple> ripples;
  final List<Bamboo> bamboo;
  final List<Bird> birds;
  final List<Petal> petals;
  final List<Lantern> lanterns;

  Scenery._({
    required this.stars,
    required this.clouds,
    required this.ridges,
    required this.ripples,
    required this.bamboo,
    required this.birds,
    required this.petals,
    required this.lanterns,
  });

  factory Scenery() => Scenery._(
    stars: _stars(),
    clouds: [
      Cloud._(
        201,
        y: 130,
        scale: 1.15,
        front: false,
        colour: 0xFFF5A284,
        opacity: 0.28,
      ),
      Cloud._(
        202,
        y: 190,
        scale: 0.9,
        front: false,
        colour: 0xFFFFC096,
        opacity: 0.24,
      ),
      Cloud._(
        203,
        y: 250,
        scale: 1.35,
        front: true,
        colour: 0xFFFFD0A0,
        opacity: 0.22,
      ),
    ],
    ridges: _ridges(),
    ripples: _ripples(),
    bamboo: _bamboo(),
    birds: _birds(),
    petals: _petals(),
    lanterns: const [
      Lantern(x: 96, y: 60, scale: 1, period: 3000, phase: 0),
      Lantern(x: 1185, y: 80, scale: 0.92, period: 4000, phase: 1.4),
    ],
  );
}

T _pick<T>(double Function() rand, List<T> items) =>
    items[(rand() * items.length).floor()];

const _tau = math.pi * 2;

/// A star that twinkles: its opacity swings round [base].
final class Star {
  final double x, y, size, base, amp, period, phase;

  const Star({
    required this.x,
    required this.y,
    required this.size,
    required this.base,
    required this.amp,
    required this.period,
    required this.phase,
  });
}

List<Star> _stars() {
  final rand = seeded(101);
  return [
    for (var i = 0; i < 60; i++)
      () {
        final size = mix(1, 2.6, rand());
        final x = rand() * 1280;
        final y = rand() * 240;
        return Star(
          x: x,
          y: y,
          size: size,
          base: mix(0.2, 0.72, rand()),
          amp: mix(0.12, 0.25, rand()),
          period: _pick(rand, const <double>[2000, 3000, 4000, 6000]),
          phase: rand() * _tau,
        );
      }(),
  ];
}

/// One ellipse of a cloud, in its 260 by 90 box.
typedef Puff = ({double cx, double cy, double rx, double ry});

/// A cloud of five puffs that drifts across and wraps round.
final class Cloud {
  final double y, scale, opacity;
  final bool front;
  final int colour;
  late final List<Puff> puffs;
  late final double baseX, ampY, periodY, phase;

  /// How many times it crosses in one loop.
  final double cycles = 1;

  Cloud._(
    int seed, {
    required this.y,
    required this.scale,
    required this.front,
    required this.colour,
    required this.opacity,
  }) {
    final rand = seeded(seed.toDouble());
    puffs = [
      for (var i = 0; i < 5; i++)
        (
          cx: 45 + i * 38 + (rand() - 0.5) * 14,
          cy: 54 - math.sin((i / 4) * math.pi) * 18 + (rand() - 0.5) * 8,
          rx: mix(26, 46, rand()),
          ry: mix(14, 26, rand()),
        ),
    ];
    baseX = (rand() * 1200).roundToDouble();
    ampY = mix(2, 5, rand());
    periodY = _pick(rand, const <double>[4000, 6000]);
    phase = rand() * _tau;
  }
}

/// A mountain ridge: heights across 1440 px, filled down to the shore, shifted by the pointer as
/// far as its [depth]. Two of them have a band of mist.
final class Ridge {
  final List<double> heights;
  final int top, bottom;
  final double depth;
  final Mist? mist;

  const Ridge({
    required this.heights,
    required this.top,
    required this.bottom,
    required this.depth,
    this.mist,
  });
}

/// A band of mist that drifts side to side.
final class Mist {
  final double top, ampX, phase, depth;

  const Mist({
    required this.top,
    required this.ampX,
    required this.phase,
    required this.depth,
  });
}

/// Heights by midpoint displacement: each halving adds a smaller random bump.
List<double> ridgeHeights(
  double seed,
  double baseY,
  double amplitude,
  int segments, [
  double biasRight = 0,
]) {
  final rand = seeded(seed);
  final points = List<double>.filled(segments + 1, 0);
  points[0] = baseY + (rand() - 0.5) * amplitude * 0.6;
  points[segments] = baseY + biasRight + (rand() - 0.5) * amplitude * 0.6;
  var step = segments;
  var bump = amplitude;
  while (step > 1) {
    final half = step >> 1;
    for (var i = 0; i < segments; i += step) {
      final middle = (points[i] + points[i + step]) * 0.5;
      points[i + half] = middle + (rand() - 0.5) * bump;
    }
    step = half;
    bump *= 0.56;
  }
  return points;
}

List<Ridge> _ridges() {
  const layers = [
    (
      seed: 12,
      baseY: 335.0,
      amp: 185.0,
      top: 0xFF5B3A66,
      bottom: 0xFF3D294D,
      depth: 0.14,
    ),
    (
      seed: 25,
      baseY: 385.0,
      amp: 155.0,
      top: 0xFF422B52,
      bottom: 0xFF2A1E3C,
      depth: 0.28,
    ),
    (
      seed: 39,
      baseY: 435.0,
      amp: 120.0,
      top: 0xFF2C1F3D,
      bottom: 0xFF1B162D,
      depth: 0.48,
    ),
    (
      seed: 51,
      baseY: 482.0,
      amp: 70.0,
      top: 0xFF1B162B,
      bottom: 0xFF100F1F,
      depth: 0.72,
    ),
  ];
  return [
    for (final (index, layer) in layers.indexed)
      () {
        final heights = ridgeHeights(
          layer.seed.toDouble(),
          layer.baseY,
          layer.amp,
          64,
          index == 0 ? -40 : 18,
        );
        if (index == 0) {
          // The far ridge gets a tall, Fuji-like peak.
          final middle = (heights.length * 0.44).floor();
          for (var k = -6; k <= 6; k++) {
            heights[middle + k] = math.min(
              heights[middle + k],
              215 + k.abs() * 18,
            );
          }
        }
        return Ridge(
          heights: heights,
          top: layer.top,
          bottom: layer.bottom,
          depth: layer.depth,
          mist: index == 1 || index == 2
              ? Mist(
                  top: layer.baseY + 28,
                  ampX: index == 1 ? 32 : -36,
                  phase: index.toDouble(),
                  depth: layer.depth + 0.08,
                )
              : null,
        );
      }(),
  ];
}

/// A glint of light on the lake that slides and flickers.
final class Ripple {
  final double x, y, width, baseOpacity, ampX, period, phase;

  const Ripple({
    required this.x,
    required this.y,
    required this.width,
    required this.baseOpacity,
    required this.ampX,
    required this.period,
    required this.phase,
  });
}

List<Ripple> _ripples() {
  final rand = seeded(303);
  return [
    for (var i = 0; i < 40; i++)
      () {
        final t = rand();
        final width = mix(24, 150, t);
        final spread = mix(55, 240, t);
        return Ripple(
          y: mix(8, 175, t * t),
          width: width,
          x: 740 + (rand() - 0.5) * spread * 2 - width * 0.5,
          baseOpacity: mix(0.25, 0.7, 1 - t * 0.5),
          ampX: mix(4, 14, rand()),
          period: _pick(rand, const <double>[2000, 2400, 3000, 4000]),
          phase: rand() * _tau,
        );
      }(),
  ];
}

/// One leaf on a stalk: where it joins and which way it points.
typedef Leaf = ({double x, double y, double dir});

/// A bamboo stalk on the shore that sways about its foot.
final class Bamboo {
  final double x, height, lean, thickness, amp, period, phase;
  final List<Leaf> leaves;

  const Bamboo({
    required this.x,
    required this.height,
    required this.lean,
    required this.thickness,
    required this.leaves,
    required this.amp,
    required this.period,
    required this.phase,
  });
}

List<Bamboo> _bamboo() {
  final rand = seeded(404);
  const xs = <double>[28, 46, 62, 85, 108, 1170, 1192, 1216, 1238, 1258];
  return [
    for (final x in xs)
      () {
        final height = mix(170, 290, rand());
        final lean = (rand() - 0.5) * 14;
        final thickness = mix(4, 7, rand());
        final leaves = <Leaf>[
          for (var k = 0; k < 5; k++)
            () {
              final y = mix(24, height * 0.65, rand());
              return (
                x: 35 + lean * (1 - y / height),
                y: y,
                dir: rand() > 0.5 ? 1.0 : -1.0,
              );
            }(),
        ];
        return Bamboo(
          x: x,
          height: height,
          lean: lean,
          thickness: thickness,
          leaves: leaves,
          amp: mix(1.4, 3.2, rand()),
          period: _pick(rand, const <double>[3000, 4000]),
          phase: x * 0.01,
        );
      }(),
  ];
}

/// A bird in the flock, flapping as it crosses.
final class Bird {
  final double baseX, top, scale, ampY, phase;

  const Bird({
    required this.baseX,
    required this.top,
    required this.scale,
    required this.ampY,
    required this.phase,
  });
}

List<Bird> _birds() {
  final rand = seeded(505);
  return [
    for (var i = 0; i < 6; i++)
      () {
        final baseX = (200 + i * 28 + (rand() - 0.5) * 12).roundToDouble();
        return Bird(
          baseX: baseX,
          top: (185 + (i - 2.5).abs() * 14).roundToDouble(),
          scale: mix(0.65, 1.05, 1 - i * 0.08),
          ampY: mix(8, 15, rand()),
          phase: rand() * _tau,
        );
      }(),
  ];
}

/// A sakura petal drifting down and across, spinning.
final class Petal {
  final double baseX, baseY, scale, cyclesY, ampX, period, spin, phase;
  final bool light;

  const Petal({
    required this.baseX,
    required this.baseY,
    required this.light,
    required this.scale,
    required this.cyclesY,
    required this.ampX,
    required this.period,
    required this.spin,
    required this.phase,
  });
}

List<Petal> _petals() {
  final rand = seeded(606);
  return [
    for (var i = 0; i < 28; i++)
      () {
        final light = rand() <= 0.35;
        final baseX = mix(0, 1280, rand()).roundToDouble();
        final baseY = mix(0, 740, rand()).roundToDouble();
        final scale = mix(0.6, 1.1, rand());
        return Petal(
          baseX: baseX,
          baseY: baseY,
          light: light,
          scale: scale,
          cyclesY: rand() > 0.5 ? 1 : 2,
          ampX: mix(14, 30, rand()),
          period: _pick(rand, const <double>[3000, 4000, 6000]),
          spin: _pick(rand, const <double>[-360, 360, 720]),
          phase: rand() * _tau,
        );
      }(),
  ];
}

/// A paper lantern hanging from the top, swaying about its string.
final class Lantern {
  final double x, y, scale, period, phase;

  const Lantern({
    required this.x,
    required this.y,
    required this.scale,
    required this.period,
    required this.phase,
  });
}
