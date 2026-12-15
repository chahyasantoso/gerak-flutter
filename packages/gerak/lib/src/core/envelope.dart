/// What changes a lane's weight over time: a release, or a run starting in the lane.
sealed class FadeEvent {
  final double at;
  final int seq;
  const FadeEvent(this.at, this.seq);
}

final class ReleaseEvent extends FadeEvent {
  final double ms;
  const ReleaseEvent(super.at, this.ms, super.seq);
}

final class StartEvent extends FadeEvent {
  const StartEvent(super.at, super.seq);
}

final class Envelope {
  /// The release weight from 0 to 1, multiplied into the lane's own weight.
  final double weight;

  /// Runs that started before this time were emptied out of the lane.
  final double epoch;

  /// Whether the weight is moving at this time.
  final bool fading;

  const Envelope(this.weight, this.epoch, this.fading);
}

/// Inserts an event, keeping the list ordered by time and then by when it was made.
void insertEvent(List<FadeEvent> events, FadeEvent event) {
  var i = events.length;
  while (i > 0) {
    if (events[i - 1].at <= event.at) break;
    i -= 1;
  }
  events.insert(i, event);
}

/// A release fades the weight to 0 over its ms, then empties the lane. A run starting during the
/// fade turns it back up at the same rate, to 1. The weight depends only on the events.
Envelope envelopeAt(List<FadeEvent> events, double time, double epoch) {
  double weight = 1;
  double slope = 0;
  double ms = 1;
  var since = double.negativeInfinity;
  var emptied = epoch;
  void advance(double to) {
    if (slope < 0) {
      final empty = since + weight * ms;
      if (empty <= to) {
        emptied = empty;
        weight = 1;
        slope = 0;
      } else {
        weight -= (to - since) / ms;
      }
    } else if (slope > 0) {
      final full = since + (1 - weight) * ms;
      if (full <= to) {
        weight = 1;
        slope = 0;
      } else {
        weight += (to - since) / ms;
      }
    }
    since = to;
  }

  for (final event in events) {
    if (event.at > time) break;
    advance(event.at);
    switch (event) {
      case ReleaseEvent(ms: final releaseMs, :final at):
        if (releaseMs <= 0) {
          emptied = at;
          weight = 1;
          slope = 0;
        } else {
          slope = -1;
          ms = releaseMs;
        }
      case StartEvent():
        if (slope < 0) slope = 1;
    }
  }
  advance(time);
  return Envelope(weight, emptied, slope != 0);
}
