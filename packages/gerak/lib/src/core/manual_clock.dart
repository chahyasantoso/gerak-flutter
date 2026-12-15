import 'types.dart';

/// A clock the caller moves: [schedule] only notes the request.
final class ManualClock implements Clock {
  double _now;
  Set<void Function()> _waiting = {};

  ManualClock([double start = 0]) : _now = start;

  @override
  double now() => _now;

  @override
  void schedule(void Function() tick) {
    _waiting.add(tick);
  }

  /// Sets now to [time] without running a tick, as when a call lands between two frames.
  void set(double time) {
    if (!(time >= _now)) {
      throw RangeError('gerak: the clock cannot move from $_now to $time');
    }
    _now = time;
  }

  /// Sets now to [time] and runs, once each, the ticks scheduled before the move.
  void to(double time) {
    set(time);
    final ticks = _waiting;
    _waiting = {};
    for (final tick in ticks) {
      tick();
    }
  }

  /// Moves now on by [ms], as `to(now() + ms)`.
  void step(double ms) => to(_now + ms);

  /// Whether a tick is waiting for the next move of the clock.
  bool pending() => _waiting.isNotEmpty;
}
