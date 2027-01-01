import 'dart:developer' show Timeline;

import 'pause.dart';

/// The clock that the screen's refreshes go by, and waiting on it.
class RefreshClock {
  /// Creates a view of the system's clock.
  const RefreshClock();

  /// The time, on the clock of a frame's time stamp.
  Duration get now => Duration(microseconds: Timeline.now);

  /// Lets the calling thread do nothing for [time], less what goes over a whole ms.
  void wait(Duration time) => pauseThread(time);
}
