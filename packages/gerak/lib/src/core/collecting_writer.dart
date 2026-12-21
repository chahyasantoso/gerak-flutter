import 'types.dart';

/// A pose [CollectingWriter] kept: the clock [time] it was written at, the [node] and a copy of the
/// [pose].
final class Written<N> {
  /// Clock ms of the write.
  final double time;

  /// The node written.
  final N node;

  /// A copy of the pose written.
  final Pose pose;
  const Written(this.time, this.node, this.pose);
}

/// A node the engine let go of, at clock [time]; [keep] when its last pose stays drawn.
final class Detached<N> {
  /// Clock ms of the detach.
  final double time;

  /// The node let go of.
  final N node;

  /// Whether the node keeps its last pose rather than going back to rest.
  final bool keep;
  const Detached(this.time, this.node, this.keep);
}

/// A cut [CollectingWriter] kept: the node's next pose is a deliberate jump.
final class Cut<N> {
  /// Clock ms of the cut.
  final double time;

  /// The node cut.
  final N node;
  const Cut(this.time, this.node);
}

/// A leaving notice [CollectingWriter] kept: the node's exit move began at [time].
final class Leaving<N> {
  /// Clock ms when the exit began.
  final double time;

  /// The node whose exit began.
  final N node;

  /// Creates a recorded leaving notice at [time] for [node].
  const Leaving(this.time, this.node);
}

/// A writer that stores a copy of every pose with the clock time it was written at.
final class CollectingWriter<N> extends Writer<N> {
  final Clock _clock;

  /// Every pose written, oldest first.
  final List<Written<N>> writes = [];

  /// Every cut, oldest first.
  final List<Cut<N>> cuts = [];

  /// Every node whose exit began, oldest first.
  final List<Leaving<N>> leavings = [];

  /// Every node let go of, oldest first.
  final List<Detached<N>> detached = [];

  /// The clock ms of each flush, the end of a frame's writes.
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
  void leaving(N node) {
    leavings.add(Leaving(_clock.now(), node));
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
