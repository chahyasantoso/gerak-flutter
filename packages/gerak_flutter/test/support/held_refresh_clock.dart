import 'package:gerak_flutter/src/thread/refresh_clock.dart';

/// Moves on only when it is told to, or when somebody waits on it.
class HeldRefreshClock implements RefreshClock {
  HeldRefreshClock(this.now);

  @override
  Duration now;

  /// How long was waited, each time.
  final List<Duration> waits = [];

  @override
  void wait(Duration time) {
    waits.add(time);
    now += time;
  }
}
