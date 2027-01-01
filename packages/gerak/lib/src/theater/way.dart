import '../core/types.dart';
import '../moves/math/ease.dart';
import '../moves/math/spring.dart';
import '../moves/springs.dart';
import '../moves/timed.dart';

/// How a thing gets from one place to another: one [Way] for all its numbers, or [Apart] for each
/// number its own.
sealed class Go {
  /// Base constructor for the two kinds.
  const Go();

  /// A spring that hardly goes past its place: what a `Role` takes when it says nothing else.
  static const Way settle = Swing(420, bounce: .1);

  /// A spring that is seen to go past its place.
  static const Way bounce = Swing(520, bounce: .32);

  /// Along a curve, slow at both ends, in 420 ms.
  static const Way glide = Glide(420);

  /// There at once.
  static const Way jump = Jump();

  /// The way of the number [key].
  Way of(String key);
}

/// Each number in a way of its own: `Apart({'opacity': Go.glide}, rest: Go.settle)`.
///
/// Numbers with the same way go together, as one run. [rest] may be another [Apart], so a special
/// change says only what is different: `Apart({'x': Go.jump}, rest: usual)`.
final class Apart extends Go {
  /// The ways of the numbers that don't go as the [rest].
  final Map<String, Way> ways;

  /// How all other numbers go.
  final Go rest;

  /// Sends the numbers in [ways] their own way, and all others as [rest] says.
  const Apart(this.ways, {required this.rest});

  @override
  Way of(String key) => ways[key] ?? rest.of(key);
}

/// One way to get somewhere. Two with the same settings are equal.
sealed class Way extends Go {
  /// How long it waits before it sets off, in ms. Until then a number goes on as it was. Under
  /// reduced motion nothing waits.
  final double late;

  /// The cue that is fired when it sets off, for what belongs to it, such as a sound. It is not
  /// fired when something else is asked for first.
  final String? cue;

  /// Base constructor for every way.
  const Way({this.late = 0, this.cue})
    : assert(late >= 0, 'a way cannot set off before it is asked for');

  /// The same way, [ms] later.
  Way after(double ms);

  /// The move that goes to [place], for whoever runs it: `way.to({'x': 40})(element.run)`.
  Bound to(Pose place);

  /// What tells it from another one.
  Record get _settings;

  @override
  Way of(String key) => this;

  @override
  bool operator ==(Object other) =>
      other is Way && other._settings == _settings;

  @override
  int get hashCode => _settings.hashCode;
}

/// A spring: it takes the speed along that a thing already has, so it can be turned round at any
/// moment.
final class Swing extends Way {
  /// How long it takes to the eye, in ms, as in [SpringOptions.feel].
  final double ms;

  /// How far it goes past its place, above -1 and below 1; 0 doesn't.
  final double bounce;

  /// Springs there in about [ms].
  const Swing(this.ms, {this.bounce = 0, super.late, super.cue});

  @override
  Swing after(double ms) =>
      Swing(this.ms, bounce: bounce, late: late + ms, cue: cue);

  @override
  Bound to(Pose place) =>
      <R>(use) => use(
        springTo,
        SpringToParams(
          to: place,
          spring: SpringOptions.feel(ms: ms, bounce: bounce),
        ),
      );

  @override
  Record get _settings => (Swing, ms, bounce, late, cue);
}

/// Along a curve in a fixed time, for what has to be there at a certain moment.
final class Glide extends Way {
  /// How long it takes, in ms; above 0.
  final double ms;

  /// The curve; `Eases.cubicInOut` when it is left out.
  final Ease? ease;

  /// How long the way is that takes [ms], as in [EaseToParams.distance]: a shorter one takes less, so
  /// what is called back halfway isn't slower on its way back.
  final Map<String, double>? distance;

  /// Goes there in [ms].
  const Glide(this.ms, {this.ease, this.distance, super.late, super.cue});

  @override
  Glide after(double ms) =>
      Glide(this.ms, ease: ease, distance: distance, late: late + ms, cue: cue);

  @override
  Bound to(Pose place) =>
      <R>(use) => use(
        _glide,
        EaseToParams(to: place, ms: ms, ease: ease, distance: distance),
      );

  @override
  Record get _settings => (Glide, ms, ease, distance, late, cue);
}

/// There at once.
final class Jump extends Way {
  /// Jumps there.
  const Jump({super.late, super.cue});

  @override
  Jump after(double ms) => Jump(late: late + ms, cue: cue);

  @override
  Bound to(Pose place) =>
      <R>(use) => use(jumpTo, place);

  @override
  Record get _settings => (Jump, late, cue);
}

/// How a thing leaves when it has no place any more.
sealed class Exit {
  /// The way it takes.
  final Way way;

  /// Base constructor for the two kinds.
  const Exit(this.way);
}

/// Back to where it came from, its role's `away`. Called back on the way, the same thing turns round
/// where it is.
final class Back extends Exit {
  /// Goes back in a spring, or by another [way].
  const Back([super.way = const Swing(320)]);
}

/// Off for good: torn off, thrown away, eaten. It isn't called back; when its role has a place again,
/// a new one comes, also while the old one is still on its way.
final class Off extends Exit {
  /// Where it goes. The numbers that are left out go on as they were.
  final Pose to;

  /// Goes off to [to] by [way].
  const Off(this.to, super.way);
}

/// [easeTo] that keeps to reduced motion, also when that is switched on halfway: only the opacity
/// still takes its time, since a fade is welcome, and every other number is there at once.
final _glide = Move<EaseToParams>(
  (t, start, params, world) {
    final pose = easeTo(t, start, params, world);
    if (pose == null || !start.calm) return pose;
    return {
      for (final MapEntry(:key, :value) in pose.entries)
        key: key == 'opacity' ? value : params.to[key]!,
    };
  },
  name: 'easeTo',
  timing: easeTo.timing,
);
