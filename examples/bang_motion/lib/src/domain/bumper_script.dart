/// The bumper's script: what it says and when each beat starts, in scene ms. Plain Dart, so the
/// timing can be read and tested without Flutter or gerak.
abstract final class Script {
  /// One full cycle; the timeline loops on it.
  static const double cycleMs = 4800;

  /// A short pause before the first move, as on the web.
  static const double startMs = 120;

  /// The accent bar, the dot and the pills come in from here.
  static const double accentsMs = startMs + 760;

  /// Everything leaves from here, in time for the loop.
  static const double exitMs = startMs + 3400;

  /// The frame shown still with reduced motion: everything in and settled.
  static const double stillMs = 2600;

  static const List<String> letters = ['g', 'e', 'r', 'a', 'k'];
  static const String badge = 'motion engine';
  static const List<String> tags = [
    'continuous',
    'composable',
    'deterministic',
  ];

  /// When letter [i] starts its arc in.
  static double letterAt(int i) => startMs + 180 + i * 75;

  /// When pill [i] starts its rise.
  static double pillAt(int i) => startMs + 1350 + i * 110;
}

/// The three beats of a cycle.
enum Beat {
  /// The badge drops in and the letters arc in one by one.
  title,

  /// The bar wipes across, the dot hops along it and the pills rise.
  accents,

  /// Everything leaves, clearing the frame for the loop.
  exit,
}

/// The beat showing at scene time [ms].
Beat beatAt(double ms) {
  if (ms < Script.accentsMs) return Beat.title;
  if (ms < Script.exitMs) return Beat.accents;
  return Beat.exit;
}
