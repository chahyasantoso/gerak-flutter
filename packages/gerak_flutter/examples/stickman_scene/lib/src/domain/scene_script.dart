/// The scene's script: when each beat starts, in scene ms, the words on screen and the two drawn
/// paths. Plain Dart, so the timing can be read and tested without Flutter or gerak.
abstract final class Script {
  /// One full cycle; the timeline loops on it.
  static const double cycleMs = 5600;

  /// The walk stops and the stickman crouches.
  static const double crouchMs = 1420;

  /// The leap through the portal starts.
  static const double leapMs = 1760;

  /// At the top of the leap, the portal wipes to the second scene.
  static const double wipeMs = 2120;

  /// The stickman lands in the second scene.
  static const double landMs = 2620;

  /// He waves, and the comet traces the ribbon.
  static const double waveMs = 2900;
  static const double traceMs = 2950;

  /// The curtain sweeps across, back to the first scene.
  static const double curtainMs = 4600;

  /// The curtain covers the whole frame; under it, everything goes back to the cycle's start.
  static const double coveredMs = 5420;

  /// The curtain fades away over the first scene, bare as at scene time 0.
  static const double revealMs = 5440;

  /// The frame shown still with reduced motion: landed, waving, the ribbon drawn.
  static const double stillMs = 4560;

  /// One full stride of the walk.
  static const double strideMs = 560;

  static const String label1 = 'SCENE 01 // NIGHT GRID';
  static const String caption1 = 'Approach & Leap';
  static const String label2 = 'SCENE 02 // GOLDEN HORIZON';
  static const String caption2 = 'Portal Landing';

  /// The leap's trail in the first scene, in frame px.
  static const String leapTrail = 'M 245 340 Q 402 10 560 340';

  /// The ribbon the comet follows in the second scene, in frame px.
  static const String ribbon =
      'M 80 396 C 210 230, 350 430, 500 250 S 760 200, 900 310';
}

/// The beats of a cycle.
enum Beat {
  /// He walks in towards the portal.
  walk,

  /// He crouches, getting ready.
  crouch,

  /// He leaps and flips through the portal, which wipes to the second scene.
  leap,

  /// He lands with a bump and a puff of dust.
  land,

  /// He waves while a comet traces the ribbon.
  wave,

  /// The curtain sweeps back to the first scene.
  curtain,
}

/// The beat showing at scene time [ms].
Beat beatAt(double ms) {
  if (ms < Script.crouchMs) return Beat.walk;
  if (ms < Script.leapMs) return Beat.crouch;
  if (ms < Script.landMs) return Beat.leap;
  if (ms < Script.waveMs) return Beat.land;
  if (ms < Script.curtainMs) return Beat.wave;
  return Beat.curtain;
}
