/// Flutter for gerak: a frame clock, a widget writer, a canvas writer, ways to combine
/// writers, and text split into letters or words.
/// It exports gerak's core too, with its `Element` as [GerakElement] so Flutter's own keeps its name.
library;

export 'package:gerak/gerak.dart' hide Element;

export 'src/canvas.dart' show CanvasWriter, GerakCanvas, CanvasDraw;
export 'src/clock.dart' show FrameClock;
export 'src/combine.dart' show composeWriters, routeWriters;
export 'src/text.dart'
    show SplitText, SplitTextBy, TextPiece, TextSplit, splitText;
export 'src/transform.dart' show poseTransform;
export 'src/widget.dart' show GerakNode, Moved, NodeState, WidgetWriter;
