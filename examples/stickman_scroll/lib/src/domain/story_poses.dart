import 'dart:math' as math;

import 'package:gerak/gerak.dart' show Pose;
import 'package:gerak/moves.dart' show Eases, MotionPath, clamp, mix, path;

/// The story's whole motion as plain functions of the scroll share `u`, 0 at the top and 1 at the
/// bottom, and of the view's size. No clock and no Flutter: the same `u` always gives the same pose,
/// so scrolling back plays everything backwards and any frame can be checked on its own.
///
/// The story runs walk (to 0.36), crouch (to 0.44), leap with a full flip (to 0.64), then stand.
/// The night fades into a golden horizon through a portal around the leap, and a ribbon draws itself
/// with a comet riding it near the end.

/// Share of the way from [start] to [end] that [u] is, clamped to 0..1.
double seg(double u, double start, double end) =>
    clamp((u - start) / (end - start), 0, 1);

/// Where the story's walk, crouch, leap and stand begin and end, as scroll shares.
abstract final class Beats {
  static const walkEnd = 0.36;
  static const crouchEnd = 0.44;
  static const leapEnd = 0.64;
}

/// The view the poses are laid out in, in logical px.
final class StoryFrame {
  final double width;
  final double height;

  const StoryFrame(this.width, this.height);

  /// The ground line's height from the top: 72% of the view.
  double get ground => height * 0.72;

  /// The stickman's hip, 56 px above the ground.
  double get hip => ground - 56;

  @override
  bool operator ==(Object other) =>
      other is StoryFrame && other.width == width && other.height == height;

  @override
  int get hashCode => Object.hash(width, height);
}

/// The stickman's body as a whole: x along the view, y above its hip line, the flip and the squash.
Pose rigPose(double u, StoryFrame frame) {
  final startX = frame.width * 0.62;
  final crouchX = frame.width * 0.42;
  final landX = frame.width * 0.24;
  if (u < Beats.walkEnd) {
    final w = seg(u, 0, Beats.walkEnd);
    final bob = -(math.sin(w * math.pi * 5)).abs() * 7;
    return {
      'x': mix(startX, crouchX, w),
      'y': bob,
      'rotate': 0,
      'scaleX': 1,
      'scaleY': 1,
    };
  }
  if (u < Beats.crouchEnd) {
    final c = Eases.quadOut(seg(u, Beats.walkEnd, Beats.crouchEnd));
    return {
      'x': crouchX,
      'y': mix(0, 12, c),
      'rotate': 0,
      'scaleX': mix(1, 1.15, c),
      'scaleY': mix(1, 0.82, c),
    };
  }
  if (u < Beats.leapEnd) {
    final l = seg(u, Beats.crouchEnd, Beats.leapEnd);
    final arc = -190 * 4 * l * (1 - l);
    // Squash to stretch at the take-off, then back to normal: each step blends from the last, so
    // nothing snaps (the web version jumped here).
    final stretch = seg(l, 0, 0.2);
    final settle = seg(l, 0.2, 0.4);
    return {
      'x': mix(crouchX, landX, Eases.sineInOut(l)),
      'y': mix(12, 0, math.min(1, l * 3)) + arc,
      'rotate': -360 * Eases.cubicInOut(l),
      'scaleX': l < 0.2 ? mix(1.15, 0.9, stretch) : mix(0.9, 1, settle),
      'scaleY': l < 0.2 ? mix(0.82, 1.14, stretch) : mix(1.14, 1, settle),
    };
  }
  return {'x': landX, 'y': 0, 'rotate': -360, 'scaleX': 1, 'scaleY': 1};
}

/// The walk's swing for a limb with [phase], fading out as the walk ends.
double walkSwing(double u, double phase) {
  final w = seg(u, 0, Beats.walkEnd);
  final fade = 1 - seg(u, 0.33, 0.38);
  return math.sin(w * math.pi * 5 + phase) * fade;
}

Pose torsoPose(double u) {
  if (u < Beats.walkEnd) {
    return {'rotate': -8 * (1 - seg(u, 0.33, Beats.walkEnd))};
  }
  if (u < Beats.crouchEnd) {
    return {
      'rotate': mix(
        0,
        -24,
        Eases.quadOut(seg(u, Beats.walkEnd, Beats.crouchEnd)),
      ),
    };
  }
  if (u < Beats.leapEnd) {
    return {
      'rotate': mix(
        -24,
        0,
        Eases.cubicInOut(seg(u, Beats.crouchEnd, Beats.leapEnd)),
      ),
    };
  }
  return {'rotate': 0};
}

/// One leg's angles: the crouch, the tuck at the top of the leap and the stance after landing.
final class LegAngles {
  final double phase;
  final double crouch;
  final double tuck;
  final double stand;

  const LegAngles(this.phase, this.crouch, this.tuck, this.stand);
}

/// The four leg joints, front leg first.
abstract final class Legs {
  static const frontUpper = LegAngles(0, 32, 56, 8);
  static const frontLower = LegAngles(0, -58, -86, -8);
  static const backUpper = LegAngles(math.pi, 24, 48, -8);
  static const backLower = LegAngles(math.pi, -48, -80, 0);
}

double _crouchToStand(double u, double from, LegAngles leg) {
  if (u < Beats.crouchEnd) {
    return mix(from, leg.crouch, seg(u, Beats.walkEnd, Beats.crouchEnd));
  }
  if (u < Beats.leapEnd) {
    final l = seg(u, Beats.crouchEnd, Beats.leapEnd);
    return l < 0.5
        ? mix(leg.crouch, leg.tuck, l * 2)
        : mix(leg.tuck, leg.stand, (l - 0.5) * 2);
  }
  return leg.stand;
}

/// A thigh: swings in the walk, then crouches, tucks and stands.
Pose thighPose(double u, LegAngles leg) => {
  'rotate': u < Beats.walkEnd
      ? walkSwing(u, leg.phase) * 32
      : _crouchToStand(u, 0, leg),
};

/// A shin: bends only backwards in the walk, then crouches, tucks and stands.
Pose shinPose(double u, LegAngles leg) => {
  'rotate': u < Beats.walkEnd
      ? -math.max(0, walkSwing(u, leg.phase)) * 46 - 6
      : _crouchToStand(u, -6, leg),
};

/// One arm's angles: its walk phase, the wind-up in the crouch, the reach in the leap and the rest.
final class ArmAngles {
  final double phase;
  final double windUp;
  final double reach;
  final double rest;

  const ArmAngles(this.phase, this.windUp, this.reach, this.rest);
}

abstract final class Arms {
  static const front = ArmAngles(math.pi, -42, 135, 16);
  static const back = ArmAngles(0, -34, 120, -14);
}

/// An upper arm: swings against the legs, winds back in the crouch, reaches up in the leap, settles.
Pose upperArmPose(double u, ArmAngles arm) {
  if (u < Beats.walkEnd) {
    return {'rotate': walkSwing(u, arm.phase) * 26};
  }
  if (u < Beats.crouchEnd) {
    return {
      'rotate': mix(0, arm.windUp, seg(u, Beats.walkEnd, Beats.crouchEnd)),
    };
  }
  if (u < Beats.leapEnd) {
    return {
      'rotate': mix(
        arm.windUp,
        arm.reach,
        Eases.cubicOut(seg(u, Beats.crouchEnd, Beats.leapEnd)),
      ),
    };
  }
  return {
    'rotate': mix(
      arm.reach,
      arm.rest,
      Eases.cubicOut(seg(u, Beats.leapEnd, 0.72)),
    ),
  };
}

/// The scarf flutters ten half-turns over the whole story.
Pose scarfPose(double u) => {'rotate': 14 + math.sin(u * math.pi * 10) * 12};

/// The top progress bar.
Pose progressPose(double u) => {'scaleX': clamp(u, 0, 1)};

/// The night's grid drifts up 60 px over the story.
Pose gridPose(double u) => {'y': -u * 60};

/// The portal that opens across the view during the leap, then fades.
Pose portalPose(double u) {
  final p = seg(u, 0.42, 0.62);
  final fade = p > 0.72 ? 1 - seg(p, 0.72, 1) : seg(p, 0, 0.15);
  return {'scale': Eases.expoInOut(p) * 32, 'opacity': fade};
}

/// The golden horizon fades in behind the portal.
Pose horizonPose(double u) => {'opacity': Eases.cubicInOut(seg(u, 0.48, 0.62))};

Pose sunPose(double u) {
  final p = Eases.cubicOut(seg(u, 0.52, 0.76));
  return {'y': mix(80, 0, p), 'scale': mix(0.75, 1, p), 'opacity': p};
}

/// The ribbon's SVG path, in a 1000 by 600 box stretched over the view.
const ribbonData = 'M 80 432 C 240 240, 390 480, 560 270 S 820 210, 940 340';

/// The ribbon, read once: shared by the drawing and the comet.
final MotionPath ribbon = path(ribbonData);

/// How much of the ribbon is drawn, as `draw` from 0 to 1, and its fade-in.
Pose ribbonPose(double u) {
  final p = seg(u, 0.68, 0.96);
  return {'draw': Eases.cubicInOut(p), 'opacity': seg(p, 0, 0.08)};
}

/// The comet at the tip of the drawn ribbon, turned along it in view px.
Pose cometPose(double u, StoryFrame frame) {
  final p = Eases.cubicInOut(seg(u, 0.68, 0.96));
  final sx = frame.width / 1000;
  final sy = frame.height / 600;
  final at = ribbon.sample(p);
  // The heading in view px, where the box is stretched, from a point a little further on.
  final step = 2 / ribbon.length;
  final ahead = ribbon.sample(math.min(1, p + step));
  final behind = ribbon.sample(math.max(0, p - step));
  final heading =
      math.atan2((ahead.y - behind.y) * sy, (ahead.x - behind.x) * sx) *
      180 /
      math.pi;
  final fadeIn = seg(u, 0.68, 0.71);
  final fadeOut = 1 - seg(u, 0.93, 0.97);
  return {
    'x': at.x * sx,
    'y': at.y * sy,
    'rotate': heading,
    'opacity': math.min(fadeIn, fadeOut),
  };
}
