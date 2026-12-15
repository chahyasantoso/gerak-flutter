/// The piece's text and timings, from the web reel. Every time is scene time in ms, where 0 is the
/// first frame the timeline shows.
abstract final class Script {
  static const word = 'gerak';
  static List<String> get letters => word.split('');

  /// When the first letter starts, after a short hold on the empty frame.
  static const startMs = 200.0;

  /// The gap between one letter's start and the next.
  static const letterGapMs = 90.0;

  /// How long each letter takes to arc down into place.
  static const letterMs = 620.0;

  /// How long each letter takes to fade in.
  static const fadeMs = 260.0;

  static const barAtMs = startMs + 760;
  static const barMs = 520.0;
  static const dotAtMs = startMs + 900;
  static const hopAtMs = startMs + 1700;

  /// The piece's length: everything has settled by then.
  static const lengthMs = 3400.0;

  /// When letter [i] starts.
  static double letterAt(int i) => startMs + i * letterGapMs;
}
