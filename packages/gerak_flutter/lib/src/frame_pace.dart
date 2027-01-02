/// What [FramePace] decides to do with a refresh the phone offers.
sealed class PaceTurn {
  const PaceTurn();
}

/// Draw this frame now, with [due] as its time stamp.
final class DrawNow extends PaceTurn {
  /// The time stamp to pass to the frame.
  final Duration due;

  /// Creates a turn that draws with [due].
  const DrawNow(this.due);
}

/// Skip this refresh and ask the phone for the next one.
final class WaitForNext extends PaceTurn {
  /// Creates a turn that waits for the next refresh.
  const WaitForNext();
}

/// Holds a 120 Hz screen to every second refresh, making up for a frame that ran long by starting
/// the next one right after it.
final class FramePace {
  /// The least time between two frames: more than a refresh at 120 Hz, less than one at 90.
  static const _apart = Duration(milliseconds: 10);

  /// How long before a refresh the phone has to be asked for it; asked later it gives the one
  /// after.
  static const _ahead = Duration(milliseconds: 2);

  Duration? _last;
  Duration? _refresh;
  bool _waited = false;

  /// Decides what to do with the refresh whose time stamp is [offered], at the time [now] on the same
  /// clock.
  PaceTurn offer(Duration offered, {required Duration now}) {
    final last = _last;
    if (last == null) return _draw(offered);
    // Either direction: a phone offers its refreshes some microseconds early or late, and after a
    // frame that made up for a long one, [last] lies ahead of what is offered next.
    final gap = offered - last;
    if (gap.abs() >= _apart) {
      // A normal second refresh at 120 Hz follows a skipped refresh; without one, the screen is
      // slower (60 or 90 Hz) or the app was idle.
      if (!_waited) _refresh = null;
      return _draw(offered);
    }
    if (gap > _ahead) _refresh = gap;
    final refresh = _refresh;
    if (refresh == null) return _wait();
    // The next frame is due a step after the last one, and its turn begins one refresh before that.
    // A long frame keeps the phone from offering anything, so that turn may have begun already.
    final step = refresh * 2;
    final late = now - (last + refresh);
    if (late < -_ahead) return _wait();
    final missed = late.inMicroseconds ~/ step.inMicroseconds;
    return _draw(last + step * (missed + 1));
  }

  /// How long the picture of the frame last drawn has to wait, from [now], so that it is not shown
  /// a refresh early.
  Duration holdBack({required Duration now}) {
    final last = _last;
    final refresh = _refresh;
    if (last == null || refresh == null) return Duration.zero;
    final wait = last - now;
    if (wait <= Duration.zero || wait > refresh) return Duration.zero;
    return wait;
  }

  DrawNow _draw(Duration due) {
    _last = due;
    _waited = false;
    return DrawNow(due);
  }

  WaitForNext _wait() {
    _waited = true;
    return const WaitForNext();
  }
}
