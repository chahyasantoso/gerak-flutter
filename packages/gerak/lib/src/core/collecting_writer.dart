import 'types.dart';

final class Written<N> {
  final double time;
  final N node;
  final Pose pose;
  const Written(this.time, this.node, this.pose);
}

final class Detached<N> {
  final double time;
  final N node;
  final bool keep;
  const Detached(this.time, this.node, this.keep);
}

final class Cut<N> {
  final double time;
  final N node;
  const Cut(this.time, this.node);
}

/// A writer that stores a copy of every pose with the clock time it was written at.
final class CollectingWriter<N> extends Writer<N> {
  final Clock _clock;
  final List<Written<N>> writes = [];
  final List<Cut<N>> cuts = [];
  final List<Detached<N>> detached = [];
  final List<double> flushes = [];

  CollectingWriter(this._clock);

  @override
  void write(N node, Pose pose) {
    writes.add(Written(_clock.now(), node, Pose.of(pose)));
  }

  @override
  void cut(N node) {
    cuts.add(Cut(_clock.now(), node));
  }

  @override
  void detach(N node, {bool keep = false}) {
    detached.add(Detached(_clock.now(), node, keep));
  }

  @override
  void flush() {
    flushes.add(_clock.now());
  }

  /// The latest pose written for [node] at or before [time], or null when none was.
  Pose? poseAt(N node, double time) {
    for (var i = writes.length - 1; i >= 0; i -= 1) {
      final written = writes[i];
      if (identical(written.node, node) && written.time <= time) {
        return written.pose;
      }
    }
    return null;
  }
}
