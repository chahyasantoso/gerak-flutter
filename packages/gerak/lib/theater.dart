/// Choreography for a screen with several states: where each thing is in each of them, and how it gets
/// there. Plain Dart; `package:gerak_flutter/theater.dart` shows it with widgets.
///
/// A library of its own, since names as short as [Back] and [Jump] don't belong in every app.
library;

export 'src/moves/math/ease.dart' show Ease, Eases;
export 'src/theater/check_states.dart';
export 'src/theater/choreography.dart' show Choreography;
export 'src/theater/role.dart';
export 'src/theater/way.dart';
