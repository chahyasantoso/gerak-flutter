/// Flutter for gerak: a frame clock, a widget writer, a canvas writer and ways to combine writers.
/// It exports gerak's core too, with its `Element` as [GerakElement] so Flutter's own keeps its name.
library;

export 'package:gerak/gerak.dart' hide Element;

export 'src/canvas.dart' show CanvasWriter, GerakCanvas, CanvasDraw;
export 'src/clock.dart' show FrameClock;
export 'src/combine.dart' show composeWriters, routeWriters;
export 'src/transform.dart' show poseTransform;
export 'src/widget.dart' show GerakNode, Moved, NodeState, WidgetWriter;
