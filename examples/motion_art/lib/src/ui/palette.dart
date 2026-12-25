import 'dart:ui';

import '../motion/actor.dart';

/// The colours that stay the same in every scene, so the eye can follow what is carried over.
abstract final class Carried {
  static const ball = Color(0xFFFF4A2E);
  static const ballLight = Color(0xFFFFC08A);
  static const ballShade = Color(0xFF9C0F3F);
  static const line = Color(0xFFFFF4DF);
}

/// The colours of one ground.
final class GroundLook {
  /// The ground itself, and the bright edge it spreads with.
  final Color base;
  final Color rim;

  /// The huge number: close to the ground, so it reads as part of it.
  final Color number;

  /// Text and the button, and what is written on the button.
  final Color ink;
  final Color onInk;

  const GroundLook({
    required this.base,
    required this.rim,
    required this.number,
    required this.ink,
    required this.onInk,
  });
}

const _squat = GroundLook(
  base: Color(0xFFFFB3CB),
  rim: Color(0xFFFFE3EA),
  number: Color(0xFFFF9BBB),
  ink: Color(0xFF4B0F33),
  onInk: Color(0xFFFFF4DF),
);
const _rest = GroundLook(
  base: Color(0xFF0B4650),
  rim: Color(0xFF3FB5A8),
  number: Color(0xFFFFF4DF),
  ink: Color(0xFFFFF4DF),
  onInk: Color(0xFF0B4650),
);
const _row = GroundLook(
  base: Color(0xFFFFC52F),
  rim: Color(0xFFFFF0B8),
  number: Color(0xFFFFB20F),
  ink: Color(0xFF4B0F33),
  onInk: Color(0xFFFFF4DF),
);

GroundLook lookOf(Ground ground) => switch (ground) {
  Ground.squat => _squat,
  Ground.rest => _rest,
  Ground.row => _row,
};

/// A fill and the colour its shaded side goes to.
typedef Tone = ({Color fill, Color shade});

const _slabTones = <Tone>[
  (fill: Color(0xFFFF9A2E), shade: Color(0xFFB83A12)),
  (fill: Color(0xFF7A1E4F), shade: Color(0xFF32051F)),
  (fill: Color(0xFF3550E8), shade: Color(0xFF14186E)),
];

/// The ground below the squat's floor line.
const Tone floorTone = (fill: Color(0xFFFF8DB0), shade: Color(0xFFF0508C));

/// The colours of the squat's slab [index], 0 at the bottom.
Tone slabTone(int index) => _slabTones[index % _slabTones.length];

/// The colours of the band [index] places from the line; negative is above it.
Tone bandTone(int index) => switch (index) {
  -2 => (fill: const Color(0xFF7A1E4F), shade: const Color(0xFF32051F)),
  -1 => (fill: const Color(0xFFFF8FB4), shade: const Color(0xFFD23E77)),
  1 => (fill: const Color(0xFF3550E8), shade: const Color(0xFF14186E)),
  _ => (fill: const Color(0xFFFF7A1F), shade: const Color(0xFFB83A12)),
};

const _rippleFills = [Color(0xFF1C7A7C), Color(0xFF13636A), Color(0xFF0E535C)];

/// The fill of the rest disc [index], 0 the smallest.
Color rippleFill(int index) => _rippleFills[index % _rippleFills.length];
