import 'dart:ui' show Rect;

import 'package:gerak/gerak.dart' show CueEvent, RunCue, TimedCue;

/// A structured finding reported by `checkScene`.
sealed class SceneFinding {
  /// Creates a [SceneFinding].
  const SceneFinding();

  /// Machine-readable kind identifier for this finding.
  String get kind;

  /// Human-readable message matching the corresponding entry in `SceneReport.findings`.
  String get message;

  /// JSON-friendly representation of this finding.
  Map<String, Object?> toJson();

  @override
  String toString() => message;
}

/// Something other than the node's pose changed a transform or opacity inside a `Moved`.
final class DrawnDiffersFinding extends SceneFinding {
  /// The tracked node label.
  final String label;

  /// Scene clock time in ms when the mismatch was detected.
  final double at;

  /// Widgets whose transform or opacity changed while the pose stayed still.
  final List<String> changed;

  @override
  final String message;

  /// Creates a [DrawnDiffersFinding].
  const DrawnDiffersFinding({
    required this.label,
    required this.at,
    required this.changed,
    required this.message,
  });

  @override
  String get kind => 'drawnDiffers';

  @override
  Map<String, Object?> toJson() => {
    'kind': kind,
    'label': label,
    'at': at,
    'changed': changed,
    'message': message,
  };
}

/// A node that moved came to rest over text it paints above.
final class HeldOverTextFinding extends SceneFinding {
  /// The tracked node label.
  final String label;

  /// The node's base name, for `allowOverlap`.
  final String base;

  /// The overlapped text snippet.
  final String text;

  /// Scene clock time in ms when the overlap was detected.
  final double at;

  @override
  final String message;

  /// Creates a [HeldOverTextFinding].
  const HeldOverTextFinding({
    required this.label,
    required this.base,
    required this.text,
    required this.at,
    required this.message,
  });

  @override
  String get kind => 'heldOverText';

  @override
  Map<String, Object?> toJson() => {
    'kind': kind,
    'label': label,
    'base': base,
    'text': text,
    'at': at,
    'message': message,
  };
}

/// A `Moved` was drawn unmoved before its engine first wrote a pose that jumped or faded it.
final class DrawnUnmovedFinding extends SceneFinding {
  /// The tracked node label.
  final String label;

  /// Scene clock time in ms when the node was first seen unmoved.
  final double since;

  /// Scene clock time in ms when the engine first wrote the node.
  final double at;

  /// Short description of the jump or fade on first write.
  final String detail;

  @override
  final String message;

  /// Creates a [DrawnUnmovedFinding].
  const DrawnUnmovedFinding({
    required this.label,
    required this.since,
    required this.at,
    required this.detail,
    required this.message,
  });

  @override
  String get kind => 'drawnUnmoved';

  @override
  Map<String, Object?> toJson() => {
    'kind': kind,
    'label': label,
    'since': since,
    'at': at,
    'detail': detail,
    'message': message,
  };
}

/// A node travelled, rotated, or scaled past reduced-motion thresholds in a continuous run.
final class ReducedTravelFinding extends SceneFinding {
  /// The tracked node label.
  final String label;

  /// Scene clock time in ms when the threshold was first exceeded.
  final double at;

  /// Maximum node-local translation displacement in logical pixels across a continuous run.
  final double translationPx;

  /// Maximum node-local rotation delta in degrees across `rotate`, `rotateX`, and `rotateY`.
  final double rotationDeg;

  /// Maximum node-local scale delta across `scaleX` and `scaleY`.
  final double scaleDelta;

  @override
  final String message;

  /// Creates a [ReducedTravelFinding].
  const ReducedTravelFinding({
    required this.label,
    required this.at,
    required this.translationPx,
    required this.rotationDeg,
    required this.scaleDelta,
    required this.message,
  });

  @override
  String get kind => 'reducedTravel';

  @override
  Map<String, Object?> toJson() => {
    'kind': kind,
    'label': label,
    'at': at,
    'translationPx': translationPx,
    'rotationDeg': rotationDeg,
    'scaleDelta': scaleDelta,
    'message': message,
  };
}

/// A move stopped returning keys it returned before, such as when it became calm, so those keys were
/// left at a value it didn't choose.
final class DroppedKeysFinding extends SceneFinding {
  /// The tracked node label.
  final String label;

  /// The move's name, or "anonymous".
  final String move;

  /// The keys it left out.
  final List<String> keys;

  /// Whether it ran under reduced motion then.
  final bool calm;

  /// Scene clock time in ms when it left them out.
  final double at;

  @override
  final String message;

  /// Creates a [DroppedKeysFinding].
  const DroppedKeysFinding({
    required this.label,
    required this.move,
    required this.keys,
    required this.calm,
    required this.at,
    required this.message,
  });

  @override
  String get kind => 'droppedKeys';

  @override
  Map<String, Object?> toJson() => {
    'kind': kind,
    'label': label,
    'move': move,
    'keys': keys,
    'calm': calm,
    'at': at,
    'message': message,
  };
}

/// A node kept moving continuously past the 5-second WCAG 2.2.2 auto-motion threshold under calm.
final class AutoMotionFinding extends SceneFinding {
  /// The tracked node label.
  final String label;

  /// Continuous active motion duration in ms.
  final double durationMs;

  @override
  final String message;

  /// Creates an [AutoMotionFinding].
  const AutoMotionFinding({
    required this.label,
    required this.durationMs,
    required this.message,
  });

  @override
  String get kind => 'autoMotion';

  @override
  Map<String, Object?> toJson() => {
    'kind': kind,
    'label': label,
    'durationMs': durationMs,
    'message': message,
  };
}

/// Something on the page still showed what was there before: the same page looked different with
/// everything on it built and painted anew.
final class OldPictureFinding extends SceneFinding {
  /// The smallest tracked node that showed it, or null when none is there.
  final String? label;

  /// The box round all that was different, in logical pixels of the page.
  final Rect where;

  /// Scene clock time in ms when it was looked at.
  final double at;

  @override
  final String message;

  /// Creates an [OldPictureFinding].
  const OldPictureFinding({
    required this.label,
    required this.where,
    required this.at,
    required this.message,
  });

  @override
  String get kind => 'oldPicture';

  @override
  Map<String, Object?> toJson() => {
    'kind': kind,
    'label': ?label,
    'where': [where.left, where.top, where.width, where.height],
    'at': at,
    'message': message,
  };
}

/// A large `RenderOpacity` held a fractional opacity across too many consecutive frames.
final class CostlyOpacityFinding extends SceneFinding {
  /// The enclosing `Moved` node label, or `'RenderOpacity'` if none encloses it.
  final String label;

  /// Number of consecutive frames the fractional opacity was held.
  final int frames;

  /// Maximum painted area in logical square pixels during the streak.
  final double area;

  @override
  final String message;

  /// Creates a [CostlyOpacityFinding].
  const CostlyOpacityFinding({
    required this.label,
    required this.frames,
    required this.area,
    required this.message,
  });

  @override
  String get kind => 'costlyOpacity';

  @override
  Map<String, Object?> toJson() => {
    'kind': kind,
    'label': label,
    'frames': frames,
    'area': area,
    'message': message,
  };
}

/// A `Snapshot` took its picture again and again with nothing changed in it.
final class SamePictureFinding extends SceneFinding {
  /// The enclosing `Moved` node's name, or `'Snapshot'` if none encloses it.
  final String label;

  /// How many times the picture was taken again and came out the same.
  final int times;

  /// The picture's size in pixels.
  final int width;

  /// The picture's size in pixels.
  final int height;

  @override
  final String message;

  /// Creates a [SamePictureFinding].
  const SamePictureFinding({
    required this.label,
    required this.times,
    required this.width,
    required this.height,
    required this.message,
  });

  @override
  String get kind => 'samePicture';

  @override
  Map<String, Object?> toJson() => {
    'kind': kind,
    'label': label,
    'times': times,
    'width': width,
    'height': height,
    'message': message,
  };
}

/// Text was drawn at many sizes in one move. A phone draws each letter again for every size it is
/// seen at, so a large piece of text that grows or shrinks can hold a frame up.
final class ResizedTextFinding extends SceneFinding {
  /// The outermost `Moved` node that changed the text's size, or `'text'` if none did.
  final String label;

  /// How many sizes the text was drawn at in the move.
  final int sizes;

  /// How many letters changed size with it.
  final int letters;

  /// The start of the text.
  final String text;

  @override
  final String message;

  /// Creates a [ResizedTextFinding].
  const ResizedTextFinding({
    required this.label,
    required this.sizes,
    required this.letters,
    required this.text,
    required this.message,
  });

  @override
  String get kind => 'resizedText';

  @override
  Map<String, Object?> toJson() => {
    'kind': kind,
    'label': label,
    'sizes': sizes,
    'letters': letters,
    'text': text,
    'message': message,
  };
}

/// A widget was built again in frame after frame while what it shows stayed the same.
final class SameBuildFinding extends SceneFinding {
  /// The type of the widget, such as `ListenableBuilder`.
  final String widget;

  /// The file and line of the app's code it comes from, such as `toy_tile.dart:120`, or null in a
  /// test that keeps no track of that.
  final String? place;

  /// In how many frames in a row it was built again.
  final int frames;

  /// When the first of them was, in ms from the start of the scene.
  final double since;

  @override
  final String message;

  /// Creates a [SameBuildFinding].
  const SameBuildFinding({
    required this.widget,
    required this.place,
    required this.frames,
    required this.since,
    required this.message,
  });

  @override
  String get kind => 'sameBuild';

  @override
  Map<String, Object?> toJson() => {
    'kind': kind,
    'widget': widget,
    'place': ?place,
    'frames': frames,
    'since': since,
    'message': message,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SameBuildFinding &&
          other.widget == widget &&
          other.place == place &&
          other.frames == frames &&
          other.since == since &&
          other.message == message;

  @override
  int get hashCode => Object.hash(widget, place, frames, since, message);
}

/// A large repaint boundary was painted again in frame after frame while nothing of it could be
/// seen: something lies over it, or there is nothing on it.
final class HiddenPaintFinding extends SceneFinding {
  /// The name of the `Moved` it is in, or its type and the place in the app's code it comes from.
  final String label;

  /// In how many frames in a row it was painted again, unseen.
  final int frames;

  /// The largest share of the page it took meanwhile, from 0 to 1.
  final double screenShare;

  @override
  final String message;

  /// Creates a [HiddenPaintFinding].
  const HiddenPaintFinding({
    required this.label,
    required this.frames,
    required this.screenShare,
    required this.message,
  });

  @override
  String get kind => 'hiddenPaint';

  @override
  Map<String, Object?> toJson() => {
    'kind': kind,
    'label': label,
    'frames': frames,
    'screenShare': screenShare,
    'message': message,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HiddenPaintFinding &&
          other.label == label &&
          other.frames == frames &&
          other.screenShare == screenShare &&
          other.message == message;

  @override
  int get hashCode => Object.hash(label, frames, screenShare, message);
}

/// Live engines still had awake elements after the scene's settle window finished.
final class AwakeAtRestFinding extends SceneFinding {
  /// Number of awake elements remaining at rest.
  final int awakeCount;

  /// Maximum allowed awake elements at rest.
  final int maxAllowed;

  /// Names of the awake elements' nodes.
  final List<String> nodes;

  @override
  final String message;

  /// Creates an [AwakeAtRestFinding].
  const AwakeAtRestFinding({
    required this.awakeCount,
    required this.maxAllowed,
    required this.nodes,
    required this.message,
  });

  @override
  String get kind => 'awakeAtRest';

  @override
  Map<String, Object?> toJson() => {
    'kind': kind,
    'awakeCount': awakeCount,
    'maxAllowed': maxAllowed,
    'nodes': nodes,
    'message': message,
  };
}

/// Serialises a [CueEvent] into a JSON-friendly map using an exhaustive switch.
Map<String, Object?> cueToJson(CueEvent event, {int? frame}) => switch (event) {
  TimedCue(:final name, :final at) => {
    'name': name,
    'at': at,
    'frame': ?frame,
    'kind': 'timed',
  },
  RunCue(:final name, :final at, :final runId, :final move) => {
    'name': name,
    'at': at,
    'frame': ?frame,
    'kind': 'run',
    'runId': runId,
    'move': move,
  },
};
