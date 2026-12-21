/// gerak: the app adds, changes and removes movements on its elements; gerak keeps the motion
/// continuous, combined, timed and repeatable.
library;

export 'src/core/collecting_writer.dart'
    show CollectingWriter, Cut, Detached, Leaving, Written;
export 'src/core/compose.dart' show identity;
export 'src/core/engine.dart' show createEngine;
export 'src/core/manual_clock.dart' show ManualClock;
export 'src/core/timeline.dart' show Timeline, createTimeline;
export 'src/core/types.dart';
export 'src/moves/pose_key.dart'
    show
        PoseKey,
        PoseTypedRead,
        checkedPose,
        debugOnUnknownPoseKey,
        pose,
        suggestPoseKey,
        unknownPoseKeys;
