import 'package:gerak/moves.dart';

/// How far each lobe of the figure eight reaches from the crossing, along x.
const trackLobe = 0.62;

/// The wooden train's figure-eight track, in the plane of the train model's `track` node and in
/// scene units: x to the toy's right, y towards its front. It starts at the crossing heading up
/// and right, loops the right lobe, crosses, loops the left lobe and comes back to the start
/// heading the same way, so a run that repeats it never kinks. The model lays its rails along it
/// and the motion runs the engine `along` it.
const trainTrackCubics = [
  Cubic(0, 0, 0.25, 0.25, trackLobe, 0.6, trackLobe, 0),
  Cubic(trackLobe, 0, trackLobe, -0.6, 0.25, -0.25, 0, 0),
  Cubic(0, 0, -0.25, 0.25, -trackLobe, 0.6, -trackLobe, 0),
  Cubic(-trackLobe, 0, -trackLobe, -0.6, -0.25, -0.25, 0, 0),
];

/// [trainTrackCubics] as a path, with its length table built once.
final MotionPath trainTrack = pathOf(trainTrackCubics);
