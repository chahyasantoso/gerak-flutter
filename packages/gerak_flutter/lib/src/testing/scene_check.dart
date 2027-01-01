import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gerak/gerak.dart'
    show
        CueEvent,
        DroppedKeys,
        EngineObserver,
        EngineStats,
        InspectableEngine,
        Pose,
        RunStatus;
import 'package:gerak/tools.dart' show formatNumber;

import '../as_picture.dart';
import '../clock.dart';
import '../curved/snapshot.dart' show Snapshot, debugOnSnapshotTaken;
import '../morph_box.dart';
import '../widget.dart';
import 'calm_switch.dart';
import 'capture.dart';
import 'hidden_paint_tracker.dart';
import 'leaps.dart';
import 'number_tracks.dart';
import 'same_build_tracker.dart';
import 'scene_finding.dart';
import 'scene_script.dart';
import 'script_input.dart';

/// What [checkScene] found.
final class SceneReport {
  /// True when there are no errors, jumps or findings, and at least one node was followed.
  final bool clean;

  /// Errors thrown while the script played.
  final List<String> errors;

  /// How many [Moved] nodes the check followed, and how many of them moved.
  final int nodes;

  /// How many of the nodes moved at all.
  final int moved;

  /// A node drawn much further from one frame to the next than in the frames around it, or drawn
  /// somewhere else for a single frame, and the same for a number that a painter or a builder
  /// shows.
  final List<String> jumps;

  /// "drawn differs" (something other than the pose changed a transform or opacity inside a
  /// `Moved`), "held over text" (a node that moved came to rest over text it paints over),
  /// "drawn unmoved" (a `Moved` drawn as it is until the engine first wrote its node, whose first
  /// pose then put it somewhere else or faded it in one frame, as a veil whose element only comes
  /// when its motion starts), and optional reduced-motion, old-picture or frame-cost findings.
  final List<String> findings;

  /// Typed, structured counterpart to [findings].
  final List<SceneFinding> structuredFindings;

  /// Cue events fired by engines observed during the check.
  final List<CueEvent> cues;

  /// Number of non-idle elements still awake across live engines after settle.
  final int awakeAtRest;

  /// Nodes still moving when the final wait reached `settle`: reported, but not a fault.
  final List<String> stillMoving;

  /// "no element" (a `Moved` whose node the engine never wrote the whole check, so it shows its
  /// child as it is, or its node's `rest` pose) and
  /// "never shown" (a `Moved` kept offstage the whole check, which finders skip): reported, but
  /// not a fault, since a node can be meant to wait.
  final List<String> warnings;

  /// How many frames the check looked at.
  final int frames;

  /// The contact sheet's path, when one was written.
  final String? sheet;

  const SceneReport({
    required this.clean,
    required this.errors,
    required this.nodes,
    required this.moved,
    required this.jumps,
    required this.findings,
    this.structuredFindings = const [],
    this.cues = const [],
    this.awakeAtRest = 0,
    required this.stillMoving,
    this.warnings = const [],
    required this.frames,
    this.sheet,
  });

  /// The report as JSON-friendly data, for a test or an agent to print.
  Map<String, Object?> toJson() => {
    'clean': clean,
    'errors': errors,
    'followed': {'nodes': nodes, 'moved': moved},
    'jumps': jumps,
    'findings': findings,
    'structuredFindings': [for (final f in structuredFindings) f.toJson()],
    'cues': [for (final c in cues) cueToJson(c)],
    'awakeAtRest': awakeAtRest,
    'stillMoving': stillMoving,
    'warnings': warnings,
    'frames': frames,
    'sheet': ?sheet,
  };

  @override
  String toString() {
    final lines = <String>[
      '${clean ? 'clean' : 'not clean'}: followed $nodes nodes, $moved moved, $frames frames',
    ];
    void section(String title, List<String> items) {
      if (items.isEmpty) return;
      lines.add('$title:');
      lines.addAll(items.map((item) => '  $item'));
    }

    section('errors', errors);
    section('jumps', jumps);
    section('findings', findings);
    section(
      'still moving (pass a name in idle if it loops on purpose)',
      stillMoving,
    );
    section('warnings', warnings);
    if (sheet != null) lines.add('sheet: $sheet');
    return lines.join('\n');
  }
}

/// A frame of a [Moved] node: how it is drawn, and its own pose.
final class _Sample extends Shown {
  final double poseX;
  final double poseY;
  final double poseRotate;
  final double poseRotateX;
  final double poseRotateY;
  final double poseScaleX;
  final double poseScaleY;

  const _Sample(
    super.frame,
    super.time,
    super.drawn,
    super.cuts, {
    required this.poseX,
    required this.poseY,
    required this.poseRotate,
    required this.poseRotateX,
    required this.poseRotateY,
    required this.poseScaleX,
    required this.poseScaleY,
  });
}

final class _SceneEngineObserver extends EngineObserver {
  final CalmSwitch calm;
  final EngineObserver? previous;
  final void Function(DroppedKeys dropped) dropped;
  final List<CueEvent> cues = [];

  _SceneEngineObserver({
    required this.calm,
    required this.dropped,
    this.previous,
  });

  Set<InspectableEngine> get engines => calm.engines;

  @override
  void onEngineCreated(InspectableEngine engine) {
    calm.add(engine);
    previous?.onEngineCreated(engine);
  }

  @override
  void onEngineDisposed(InspectableEngine engine) {
    engines.remove(engine);
    previous?.onEngineDisposed(engine);
  }

  @override
  void onCue(InspectableEngine engine, CueEvent event) {
    cues.add(event);
    previous?.onCue(engine, event);
  }

  @override
  void onDroppedKeys(InspectableEngine engine, DroppedKeys event) {
    dropped(event);
    previous?.onDroppedKeys(engine, event);
  }

  @override
  void onTick(InspectableEngine engine, double now, EngineStats stats) {
    previous?.onTick(engine, now, stats);
  }
}

/// One `Snapshot`'s last picture, and how often a new one was the same.
final class _PictureTracker {
  final String label;
  int width = 0;
  int height = 0;
  int same = 0;
  Uint32List? _last;

  _PictureTracker(this.label);

  void add(int width, int height, Uint32List pixels) {
    if (width == this.width && height == this.height && _isLast(pixels)) {
      same += 1;
    }
    this.width = width;
    this.height = height;
    _last = pixels;
  }

  bool _isLast(Uint32List pixels) {
    final last = _last;
    if (last == null || last.length != pixels.length) return false;
    for (var i = 0; i < pixels.length; i += 1) {
      if (pixels[i] != last[i]) return false;
    }
    return true;
  }
}

final class _OpacityTracker {
  String name;
  String base;
  String label;
  int streak = 0;
  int maxStreak = 0;
  double maxArea = 0;

  _OpacityTracker({
    required this.name,
    required this.base,
    required this.label,
  });
}

/// The sizes one piece of text is drawn at while it changes size.
final class _TextSizes {
  /// A move is over once the size has held for this many frames.
  static const _still = 10;

  final Set<(int, int)> _now = {};
  (int, int)? _last;
  int _held = 0;

  /// The most sizes in one move, and the node that changed them then.
  int most = 0;
  GerakNode? by;

  /// What the text said then. Its render object can't be asked later: it may be disposed by the end.
  String words = '';

  /// [size] is how the text is drawn in this frame, in the steps the engine keeps letters at.
  void add(
    (int, int) size,
    GerakNode? Function() mover,
    String Function() read,
  ) {
    if (size == _last) {
      _held += 1;
      if (_held < _still) return;
      _now
        ..clear()
        ..add(size);
      return;
    }
    _held = 0;
    _last = size;
    _now.add(size);
    if (_now.length <= most) return;
    most = _now.length;
    by = mover();
    words = read();
  }

  /// The text isn't drawn in this frame.
  void hide() {
    _now.clear();
    _last = null;
    _held = 0;
  }
}

/// The steps that Flutter's graphics engine keeps letters at, 1/200, on a phone with 3 pixels to
/// each logical one.
const _sizeSteps = 200 * 3;

/// How large [box] is drawn, in [_sizeSteps].
int _drawnScale(RenderObject box, RenderObject root) {
  final m = box.getTransformTo(root).storage;
  final w = m[15] == 0 ? 1.0 : m[15].abs();
  final across = math.sqrt(m[0] * m[0] + m[1] * m[1]);
  final down = math.sqrt(m[4] * m[4] + m[5] * m[5]);
  return (math.max(across, down) / w * _sizeSteps).round();
}

final class _Track {
  final String name;
  final String base;

  /// The name of the nearest named node it is drawn inside, if any.
  final String? inside;
  final List<_Sample> samples = [];
  Pose? lastPose;
  List<(String, String)>? lastOwners;
  bool reportedDrawn = false;
  final Set<String> reportedOver = {};
  _Track(this.name, this.base, this.inside);

  /// The name findings give it: with the named node it sits in, so a count's digit reads
  /// `roll in#19 (in track 3)` rather than only `roll in#19`.
  String get label => inside == null ? name : '$name (in $inside)';

  bool get moved {
    if (samples.length < 2) return false;
    final first = samples.first.drawn;
    return samples.any(
      (s) =>
          _distance(first, s.drawn) > 0.5 ||
          _sizeDistance(first, s.drawn) > 0.5 ||
          _radiusDistance(first, s.drawn) > 0.5 ||
          _opacityStep(first, s.drawn) > 0.01,
    );
  }

  bool restingAt(int frame, {int frames = 3}) {
    if (samples.length < frames + 1 || samples.last.frame != frame) {
      return false;
    }
    final tail = samples.sublist(samples.length - frames - 1);
    for (var i = 1; i < tail.length; i += 1) {
      if (tail[i].frame != tail[i - 1].frame + 1) return false;
      if (_distance(tail[i - 1].drawn, tail[i].drawn) > 0.01) return false;
      if (_sizeDistance(tail[i - 1].drawn, tail[i].drawn) > 0.01) return false;
      if (_radiusDistance(tail[i - 1].drawn, tail[i].drawn) > 0.01) {
        return false;
      }
      // A node fading in place (a switcher's children, a veil) is still on the move, so what
      // it shows over is not held yet.
      if (_opacityStep(tail[i - 1].drawn, tail[i].drawn) > 0.001) return false;
    }
    return true;
  }
}

double _distance(Pose a, Pose b) {
  final dx = (b['x'] ?? 0) - (a['x'] ?? 0);
  final dy = (b['y'] ?? 0) - (a['y'] ?? 0);
  return math.sqrt(dx * dx + dy * dy);
}

double _sizeDistance(Pose a, Pose b) {
  if (!a.containsKey('width') || !b.containsKey('width')) return 0;
  final dw = (b['width'] ?? 0) - (a['width'] ?? 0);
  final dh = (b['height'] ?? 0) - (a['height'] ?? 0);
  return math.sqrt(dw * dw + dh * dh);
}

double _radiusDistance(Pose a, Pose b) {
  if (!a.containsKey('radiusTL') || !b.containsKey('radiusTL')) return 0;
  final dtl = (b['radiusTL'] ?? 0) - (a['radiusTL'] ?? 0);
  final dtr = (b['radiusTR'] ?? 0) - (a['radiusTR'] ?? 0);
  final dbr = (b['radiusBR'] ?? 0) - (a['radiusBR'] ?? 0);
  final dbl = (b['radiusBL'] ?? 0) - (a['radiusBL'] ?? 0);
  return math.sqrt(dtl * dtl + dtr * dtr + dbr * dbr + dbl * dbl);
}

double _opacityStep(Pose a, Pose b) =>
    ((b['opacity'] ?? 1) - (a['opacity'] ?? 1)).abs();

bool _samePose(Pose? a, Pose b) {
  if (a == null || a.length != b.length) return false;
  for (final MapEntry(:key, :value) in b.entries) {
    if (a[key] != value) return false;
  }
  return true;
}

String _number(double value) => value.toStringAsFixed(3);

/// The transforms and opacities inside a `Moved`, below its own, stopping at a nested `Moved`:
/// each named by its widget and the widget that built it, with its value.
List<(String, String)> _ownersInside(Element moved) {
  Element? offstage;
  void findOffstage(Element element) {
    if (offstage != null) return;
    if (isMovedOffstage(element.widget)) {
      offstage = element;
      return;
    }
    element.visitChildElements(findOffstage);
  }

  moved.visitChildElements(findOffstage);
  if (offstage == null) return const [];
  final parts = <(String, String)>[];
  final counts = <String, int>{};
  void add(Element element, String value) {
    final base = '${element.widget.runtimeType}${_builtBy(element, moved)}';
    final count = (counts[base] ?? 0) + 1;
    counts[base] = count;
    parts.add((count == 1 ? base : '$base#$count', value));
  }

  void visit(Element element) {
    final widget = element.widget;
    if (widget is Moved) return;
    switch (widget) {
      case Transform(:final transform) when !transform.isIdentity():
        add(element, transform.storage.map(_number).join(','));
      case Opacity(:final opacity) when opacity != 1:
        add(element, _number(opacity));
      case FadeTransition(:final opacity) when opacity.value != 1:
        add(element, _number(opacity.value));
      case FractionalTranslation(:final translation)
          when translation != Offset.zero:
        add(element, '${_number(translation.dx)},${_number(translation.dy)}');
    }
    element.visitChildElements(visit);
  }

  offstage!.visitChildElements(visit);
  return parts;
}

/// Flutter's own fades, slides and scales, which run on their own ticker.
final _implicitAnimation = RegExp(
  r'\b(Animated(Opacity|Slide|Scale|Rotation|Align|Padding|Positioned|Container)|'
  r'(Fade|Slide|Scale|Rotation)Transition)\b',
);

/// Builders that only pass a value through, skipped when naming who built a widget.
const _passThrough = {
  'Builder',
  'StatefulBuilder',
  'AnimatedBuilder',
  'ListenableBuilder',
  'ValueListenableBuilder',
};

/// " in Owner": the nearest public widget above [element] that builds others, below [moved].
String _builtBy(Element element, Element moved) {
  String? owner;
  element.visitAncestorElements((ancestor) {
    if (identical(ancestor, moved)) return false;
    if (ancestor is! ComponentElement) return true;
    final type = '${ancestor.widget.runtimeType}';
    if (type.startsWith('_') || _passThrough.contains(type)) return true;
    owner = type;
    return false;
  });
  return owner == null ? '' : ' in $owner';
}

/// The owners in [now] that are new, gone or changed since [before].
List<String> _changedOwners(
  List<(String, String)> before,
  List<(String, String)> now,
) {
  final old = {for (final (label, value) in before) label: value};
  final fresh = {for (final (label, value) in now) label: value};
  return [
    for (final MapEntry(:key, :value) in fresh.entries)
      if (old[key] != value) key,
    for (final key in old.keys)
      if (!fresh.containsKey(key)) key,
  ];
}

bool _sameOwners(List<(String, String)>? a, List<(String, String)> b) {
  if (a == null || a.length != b.length) return false;
  for (var i = 0; i < a.length; i += 1) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// The box a `Moved` draws its child in: below its own transform, opacity, interaction gate,
/// offstage and optional `MorphBox`.
RenderBox? _drawnBox(Element moved) {
  var render = moved.renderObject;
  while (render != null &&
      (isLayoutProbe(render) ||
          isMovedBoundary(render) ||
          isMovedInteraction(render) ||
          isMorphBox(render) ||
          render is RenderTransform ||
          render is RenderOpacity ||
          render is RenderOffstage ||
          render is RenderRepaintBoundary)) {
    final child = (render as RenderObjectWithChildMixin<RenderObject>).child;
    if (child == null) break;
    render = child;
  }
  return render is RenderBox && render.attached && render.hasSize
      ? render
      : null;
}

/// The [MorphBox] render object directly inside a [Moved] driven by the same [node], if any.
RenderBox? _morphBoxOf(Element moved, GerakNode node) {
  var render = moved.renderObject;
  while (render != null &&
      (isLayoutProbe(render) ||
          isMovedBoundary(render) ||
          isMovedInteraction(render) ||
          render is RenderTransform ||
          render is RenderOpacity ||
          render is RenderOffstage ||
          render is RenderRepaintBoundary)) {
    final child = (render as RenderObjectWithChildMixin<RenderObject>).child;
    if (child == null) break;
    render = child;
  }
  if (render is RenderBox &&
      render.attached &&
      render.hasSize &&
      isMorphBox(render) &&
      identical(morphBoxNodeOf(render), node)) {
    return render;
  }
  return null;
}

/// Where [object] can be seen on screen, in global coordinates: its box cut by every clip above
/// it (a `ClipRect`, a `MorphBox`, a scroll view's edge), or null when nothing of it shows because
/// it is offstage, under an opacity of 0, or clipped away.
///
/// With [unturned], the box is taken as if no turn applied about its own centre: scaled and moved
/// as drawn, but upright. A round plate that spins keeps the room it has at rest, rather than the
/// box round its turned square, which grows to about 1.4 times as wide at 45 degrees.
Rect? _visibleRect(RenderBox object, {bool unturned = false}) {
  if (object is RenderAsPicture && object.opacity == 0) return null;
  final toScreen = object.getTransformTo(null);
  final morph = morphBoxBoundsOf(object);
  final localRect = morph?.rect ?? (Offset.zero & object.size);
  if (localRect.isEmpty) return null;
  var rect = unturned
      ? _uprightRect(toScreen, localRect)
      : MatrixUtils.transformRect(toScreen, localRect);
  RenderObject child = object;
  for (var parent = object.parent; parent != null; parent = parent.parent) {
    if (parent is RenderOffstage && parent.offstage) return null;
    if (parent is RenderOpacity && parent.opacity == 0) return null;
    if (parent is RenderAnimatedOpacity && parent.opacity.value == 0) {
      return null;
    }
    if (parent is RenderSliverOpacity && parent.opacity == 0) return null;
    if (parent is RenderAsPicture && parent.opacity == 0) return null;
    final clip = parent.describeApproximatePaintClip(child);
    if (clip != null) {
      rect = rect.intersect(
        MatrixUtils.transformRect(child.getTransformTo(null), clip),
      );
      if (rect.width <= 0 || rect.height <= 0) return null;
    }
    child = parent;
  }
  return rect;
}

/// A box of [localRect] drawn by [transform], with any turn taken out: centred where the transform
/// puts its centre, as wide and tall as the transform stretches its sides.
Rect _uprightRect(Matrix4 transform, Rect localRect) {
  final centre = MatrixUtils.transformPoint(transform, localRect.center);
  final origin = MatrixUtils.transformPoint(transform, localRect.topLeft);
  final across =
      MatrixUtils.transformPoint(transform, localRect.topRight) - origin;
  final down =
      MatrixUtils.transformPoint(transform, localRect.bottomLeft) - origin;
  return Rect.fromCenter(
    center: centre,
    width: across.distance,
    height: down.distance,
  );
}

/// The corners of [object] when it paints a solid colour over the whole of its box but for its
/// rounded corners, as a `ColoredBox`, a `Container` with a colour, a `MorphBox` with an opaque
/// colour, or a `Material` surface: [BorderRadius.zero] when they are square, and null when it
/// paints no solid colour.
BorderRadius? _solidCorners(RenderObject object) {
  if (object is! RenderBox || !object.hasSize) return null;
  if (isMorphBox(object)) {
    final color = morphBoxColorOf(object);
    if (color == null || color.a < 1) return null;
    return morphBoxBoundsOf(object)?.radius;
  }
  if (object is RenderDecoratedBox) {
    final decoration = object.decoration;
    if (object.position != DecorationPosition.background ||
        decoration is! BoxDecoration ||
        (decoration.color?.a ?? 0) < 1 ||
        decoration.shape != BoxShape.rectangle ||
        decoration.gradient != null ||
        decoration.image != null) {
      return null;
    }
    return decoration.borderRadius?.resolve(TextDirection.ltr) ??
        BorderRadius.zero;
  }
  if (object is RenderPhysicalModel) {
    if (object.color.a < 1 || object.shape != BoxShape.rectangle) return null;
    return object.borderRadius?.resolve(TextDirection.ltr) ?? BorderRadius.zero;
  }
  if (object is RenderPhysicalShape) {
    return object.color.a >= 1 && object.clipper == null
        ? BorderRadius.zero
        : null;
  }
  // `ColoredBox` makes a private render object, so it is known by the widget that made it.
  final creator = object.debugCreator;
  return creator is DebugCreator &&
          creator.element.widget is ColoredBox &&
          (creator.element.widget as ColoredBox).color.a >= 1
      ? BorderRadius.zero
      : null;
}

/// Whether a solid box drawn over [rect], with [corners] rounded and scaled by [scale], covers
/// all of [area]. It covers all of [rect] but its corners, so [area] has to fit between its top
/// and bottom corners or between its left and right ones; a corner on either side counts on
/// both, as a directional one may be on either.
bool _covers(Rect rect, BorderRadius corners, double scale, Rect area) {
  bool fits(Rect inner) =>
      inner.left <= area.left + 0.5 &&
      inner.top <= area.top + 0.5 &&
      inner.right >= area.right - 0.5 &&
      inner.bottom >= area.bottom - 0.5;
  final top = math.max(corners.topLeft.y, corners.topRight.y) * scale;
  final bottom = math.max(corners.bottomLeft.y, corners.bottomRight.y) * scale;
  final side =
      [
        corners.topLeft.x,
        corners.topRight.x,
        corners.bottomLeft.x,
        corners.bottomRight.x,
      ].reduce(math.max) *
      scale;
  return fits(
        Rect.fromLTRB(
          rect.left,
          rect.top + top,
          rect.right,
          rect.bottom - bottom,
        ),
      ) ||
      fits(
        Rect.fromLTRB(
          rect.left + side,
          rect.top,
          rect.right - side,
          rect.bottom,
        ),
      );
}

bool _isInside(RenderObject inner, RenderObject outer) {
  for (RenderObject? at = inner; at != null; at = at.parent) {
    if (identical(at, outer)) return true;
  }
  return false;
}

/// Opacity inherited by [box] from every `RenderOpacity`, `RenderAnimatedOpacity`,
/// `RenderSliverOpacity` and `RenderAsPicture` wrapping it, including [box] itself when it is an
/// `AsPicture` fading its child.
double _effectiveOpacity(RenderObject box) {
  var opacity = box is RenderAsPicture ? box.opacity : 1.0;
  for (RenderObject? at = box.parent; at != null; at = at.parent) {
    if (at is RenderOpacity) {
      opacity *= at.opacity;
    } else if (at is RenderAnimatedOpacity) {
      opacity *= at.opacity.value;
    } else if (at is RenderSliverOpacity) {
      opacity *= at.opacity;
    } else if (at is RenderAsPicture) {
      opacity *= at.opacity;
    }
  }
  return opacity.clamp(0.0, 1.0).toDouble();
}

/// The name of the nearest `Moved` above [element] whose node has a name other than [own], or
/// null when there is none.
String? _namedAbove(Element element, String own) {
  String? found;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is Moved &&
        widget.node.name.isNotEmpty &&
        widget.node.name != own) {
      found = widget.node.name;
      return false;
    }
    return true;
  });
  return found;
}

/// Total cut count for a [Moved] element and all enclosing `Moved` ancestors.
int _cutsWithAncestors(Element element, GerakNode node) {
  var cuts = node.cuts;
  element.visitAncestorElements((ancestor) {
    if (ancestor.widget is Moved) {
      cuts += (ancestor.widget as Moved).node.cuts;
    }
    return true;
  });
  return cuts;
}

/// Plays [script] on the app that [app] builds, a frame at a time on the test's fake clock, and
/// reports what would look wrong on screen: jumps of any `Moved` as it is drawn (layout and
/// transform together) and of the numbers a painter or a builder shows, a transform or opacity
/// inside a `Moved` changed by something other than its pose, and a node that moved and came to rest
/// over text. With [sheet], writes a contact sheet of each `frame` step as a PNG.
///
/// Call it inside `testWidgets`. Every `FrameClock` reads the test's frame time while it runs, so
/// the app needs no clock of its own. Name nodes (`GerakNode(name: ...)`) so findings can name
/// them; a repeated name is numbered `name#2` and on. [allowOverlap] names nodes meant to rest
/// over text; a name ending in ` *` also covers every node named after it, such as `'title *'`
/// for `title 0`, `title 1` and on, the letters of a `SplitText` or `SwapText` named `title`. [idle] names nodes that loop for as long as the screen shows, such as a creature
/// breathing: the wait to settle does not wait for them, and they are not listed as still moving.
/// Their jumps and other findings are still reported. [padding] gives the view a notch and home bar (`MediaQuery.padding`), as a phone
/// has. [atFrame] runs at each `frame` step, sheet or not, before the sheet captures it: a walk that
/// leaves slow drawing out of its other frames, such as a 3D view's, can pump one more frame there
/// that draws it. What it throws in that frame is reported as the walk's errors.
///
/// [calm] checks the scene under reduced motion, and a [CalmStep] switches it on or off on the way. Any
/// check reports a move that stops returning a key it returned before, as one that leaves a key out
/// when it is calm does; [allowDroppedKeys] names nodes where that is meant, as [allowOverlap] does.
///
/// [checkCost] also reports what costs frames: a fade of over [costlyOpacityArea] px² held for more
/// than [costlyOpacityFrames] frames, more than [maxAwakeAtRest] elements awake at rest, and a
/// `Snapshot`, or an `AsPicture` without a node, whose picture was taken again more than
/// [maxSamePictures] times with nothing changed.
/// It reports text of [resizedTextLetters] letters or more in all that one move drew at more than
/// [maxTextSizes] sizes, too: each letter is drawn again for every size.
/// [allowCostlyOpacity], [allowSamePictures] and [allowResizedText] name nodes to leave out, as
/// [allowOverlap] does.
///
/// A number with no place on screen, such as how full a glass is that a painter draws, is judged by
/// the range it covers. What is set on purpose, by `set`, `jumpTo` or `cut`, is no jump.
/// [allowNumberJumps] names what may jump, such as a count that goes up by one: a node for all its
/// numbers, or `node.key` for one of them.
///
/// [checkRepaints] looks for things that still show what was there before: after every step it
/// holds the page against the same page with everything on it built and painted anew, as a hot
/// reload does, and reports where the two differ by more than a pixel's shift. What keeps something
/// across builds, as a `State` that caches a picture, has to let go of it in `State.reassemble`, or
/// this can't see through it.
Future<SceneReport> checkScene(
  WidgetTester tester,
  Widget Function() app,
  SceneScript script, {
  String? sheet,
  Size size = const Size(800, 600),
  EdgeInsets padding = EdgeInsets.zero,
  double fps = 60,
  Set<String> allowOverlap = const {},
  Set<String> idle = const {},
  bool loadFonts = true,
  Future<void> Function(String label)? atFrame,
  bool calm = false,
  bool checkCost = false,
  int maxAwakeAtRest = 0,
  int costlyOpacityFrames = 10,
  double costlyOpacityArea = 40000,
  Set<String> allowCostlyOpacity = const {},
  int maxSamePictures = 2,
  Set<String> allowSamePictures = const {},
  int maxTextSizes = 6,
  int resizedTextLetters = 20,
  Set<String> allowResizedText = const {},
  Set<String> allowAutoMotion = const {},
  Set<String> allowReducedTravel = const {},
  Set<String> allowDroppedKeys = const {},
  Set<String> allowNumberJumps = const {},
  bool checkRepaints = false,
}) async {
  final errors = <String>[];
  final structuredFindings = <SceneFinding>[];
  final seen =
      LinkedHashMap<GerakNode, ({bool written, bool shown})>.identity();
  // Nodes seen on screen before the engine first wrote them: when first seen, and how they were
  // last drawn then, to hold against their first written pose.
  final bare =
      LinkedHashMap<
        GerakNode,
        ({double sinceMs, Offset centre, double opacity})
      >.identity();
  final tracks = LinkedHashMap<GerakNode, _Track>.identity();
  final numbers = NumberTracks();
  final sameBuilds = checkCost ? SameBuildTracker() : null;
  final hiddenPaints = checkCost ? HiddenPaintTracker() : null;
  final opacityTrackers =
      LinkedHashMap<RenderOpacity, _OpacityTracker>.identity();
  final textSizes = LinkedHashMap<RenderParagraph, _TextSizes>.identity();
  final nodeScales = LinkedHashMap<GerakNode, int>.identity();
  final picturesTaken = <(RenderBox, ui.Image)>[];
  // What was found to show something old, each told of once.
  final oldPictures = <String?>{};
  final pictureTrackers = LinkedHashMap<RenderBox, _PictureTracker>.identity();
  final nameCounts = <String, int>{};
  final names =
      LinkedHashMap<GerakNode, ({String name, String base})>.identity();
  final captured = <CapturedFrame>[];
  final boundaryKey = GlobalKey();
  final frameMicros = 1e6 / fps;
  var frame = 0;
  var startMicros = 0;
  final calmSwitch = CalmSwitch(on: calm);

  double timeMs() => frame * 1000 / fps;
  String at() => '${formatNumber(timeMs())} ms';

  bool isIdle(_Track track) => _allowed(idle, track);

  ({String name, String base}) nameOf(GerakNode node) =>
      names.putIfAbsent(node, () {
        final base = node.name.isEmpty ? 'node' : node.name;
        final count = (nameCounts[base] ?? 0) + 1;
        nameCounts[base] = count;
        return (name: count == 1 ? base : '$base#$count', base: base);
      });

  _Track trackOf(GerakNode node, Element element) =>
      tracks.putIfAbsent(node, () {
        final (:name, :base) = nameOf(node);
        return _Track(name, base, _namedAbove(element, node.name));
      });

  void takeErrors() {
    for (
      var error = tester.takeException();
      error != null;
      error = tester.takeException()
    ) {
      errors.add('at ${at()}: $error');
    }
  }

  final view = Offset.zero & size;

  void record() {
    final recordedNodes = Set<GerakNode>.identity();

    void recordBareAndSample({
      required GerakNode node,
      required Element element,
      required RenderBox sampleBox,
      required Offset centre,
      required Rect bounds,
      required double opacity,
      required Pose drawn,
    }) {
      final track = trackOf(node, element);
      if (node.writes == 0) {
        if (opacity >= 0.05 &&
            (_visibleRect(sampleBox)?.overlaps(view) ?? false)) {
          bare[node] = (
            sinceMs: bare[node]?.sinceMs ?? timeMs(),
            centre: centre,
            opacity: opacity,
          );
        }
      } else if (bare.remove(node) case final was?) {
        // Drawn as it is until the engine first wrote it: a finding when that first pose is
        // somewhere else or faded, as a veil whose element only comes when its guide starts.
        // An element whose first pose is where the node stood, as one made on a first tap,
        // takes over without a step.
        final moved = (centre - was.centre).distance;
        final faded = (opacity - was.opacity).abs();
        if (moved > 24 || faded > 0.3) {
          final nowMs = timeMs();
          final detail = faded > 0.3
              ? 'opacity ${_number(was.opacity)} to ${_number(opacity)}'
              : 'moved ${formatNumber(moved)} px';
          final message =
              'drawn unmoved: ${track.label} shows as it is from ${formatNumber(was.sinceMs)} ms, '
              'before the engine first writes it at ${at()} ($detail); '
              'make its element at once with its rest pose, or give the node a starting pose '
              '(GerakNode(rest: {\'opacity\': 0}))';
          structuredFindings.add(
            DrawnUnmovedFinding(
              label: track.label,
              since: was.sinceMs,
              at: nowMs,
              detail: detail,
              message: message,
            ),
          );
        }
      }
      final nodePose = node.pose;
      final baseScale = nodePose['scale'] ?? 1.0;
      track.samples.add(
        _Sample(
          frame,
          timeMs(),
          drawn,
          _cutsWithAncestors(element, node),
          poseX: nodePose['x'] ?? 0.0,
          poseY: nodePose['y'] ?? 0.0,
          poseRotate: nodePose['rotate'] ?? 0.0,
          poseRotateX: nodePose['rotateX'] ?? 0.0,
          poseRotateY: nodePose['rotateY'] ?? 0.0,
          poseScaleX: baseScale * (nodePose['scaleX'] ?? 1.0),
          poseScaleY: baseScale * (nodePose['scaleY'] ?? 1.0),
        ),
      );
    }

    for (final element in find.byType(Moved, skipOffstage: false).evaluate()) {
      if ((element.widget as Moved).mirror) continue;
      final node = (element.widget as Moved).node;
      final was = seen[node];
      final shown = node.state.isShown;
      final morphBox = shown ? _morphBoxOf(element, node) : null;
      final box = shown ? _drawnBox(element) : null;
      seen[node] = (
        written: (was?.written ?? false) || node.writes > 0,
        shown: (was?.shown ?? false) || shown,
      );
      if (!shown || (box == null && morphBox == null)) continue;
      recordedNodes.add(node);
      final morphBounds = morphBox == null ? null : morphBoxBoundsOf(morphBox);
      final RenderBox sampleBox;
      final Offset centre;
      final Rect bounds;
      final double opacity;
      final Pose drawn;
      if (morphBox != null && morphBounds != null) {
        sampleBox = morphBox;
        final toScreen = morphBox.getTransformTo(null);
        final upright = _uprightRect(toScreen, morphBounds.rect);
        centre = upright.center;
        bounds = MatrixUtils.transformRect(toScreen, morphBounds.rect);
        opacity = _effectiveOpacity(morphBox);
        drawn = {
          'x': centre.dx,
          'y': centre.dy,
          'width': upright.width,
          'height': upright.height,
          'radiusTL': morphBounds.radius.topLeft.x,
          'radiusTR': morphBounds.radius.topRight.x,
          'radiusBR': morphBounds.radius.bottomRight.x,
          'radiusBL': morphBounds.radius.bottomLeft.x,
          'opacity': opacity,
          'inView': bounds.overlaps(view) ? 1 : 0,
        };
      } else {
        sampleBox = box!;
        final toScreen = box.getTransformTo(null);
        centre = MatrixUtils.transformPoint(
          toScreen,
          box.size.center(Offset.zero),
        );
        bounds = MatrixUtils.transformRect(toScreen, Offset.zero & box.size);
        opacity = _effectiveOpacity(box);
        drawn = {
          'x': centre.dx,
          'y': centre.dy,
          'opacity': opacity,
          'inView': bounds.overlaps(view) ? 1 : 0,
        };
      }
      recordBareAndSample(
        node: node,
        element: element,
        sampleBox: sampleBox,
        centre: centre,
        bounds: bounds,
        opacity: opacity,
        drawn: drawn,
      );
      final track = trackOf(node, element);
      final owners = _ownersInside(element);
      final pose = node.pose;
      if (!track.reportedDrawn &&
          track.lastOwners != null &&
          !_sameOwners(track.lastOwners, owners) &&
          _samePose(track.lastPose, pose)) {
        track.reportedDrawn = true;
        final changed = _changedOwners(track.lastOwners!, owners);
        final flutters = {
          for (final label in changed)
            ?_implicitAnimation.allMatches(label).lastOrNull?.group(0),
        };
        final nowMs = timeMs();
        final message =
            'drawn differs: ${track.label} has a transform or opacity inside its Moved that changed '
            'at ${at()} while its pose did not (${changed.join(', ')}); '
            '${flutters.isEmpty ? 'let the pose carry it, or give that widget a still node of its own' : '${flutters.join(' and ')} animates on its own ticker, beside gerak\'s frames: use Eased in its place, or let the pose carry it'}';
        structuredFindings.add(
          DrawnDiffersFinding(
            label: track.label,
            at: nowMs,
            changed: changed,
            message: message,
          ),
        );
      }
      track.lastOwners = owners;
      track.lastPose = pose;
    }

    for (final element
        in find.byType(MorphBox, skipOffstage: false).evaluate()) {
      final node = (element.widget as MorphBox).node;
      if (recordedNodes.contains(node)) continue;
      final was = seen[node];
      final shown = node.state.isShown;
      final render = element.renderObject;
      final morphBounds = shown && render != null
          ? morphBoxBoundsOf(render)
          : null;
      seen[node] = (
        written: (was?.written ?? false) || node.writes > 0,
        shown: (was?.shown ?? false) || shown,
      );
      if (!shown || render is! RenderBox || morphBounds == null) continue;
      recordedNodes.add(node);
      final toScreen = render.getTransformTo(null);
      final upright = _uprightRect(toScreen, morphBounds.rect);
      final centre = upright.center;
      final bounds = MatrixUtils.transformRect(toScreen, morphBounds.rect);
      final opacity = _effectiveOpacity(render);
      recordBareAndSample(
        node: node,
        element: element,
        sampleBox: render,
        centre: centre,
        bounds: bounds,
        opacity: opacity,
        drawn: {
          'x': centre.dx,
          'y': centre.dy,
          'width': upright.width,
          'height': upright.height,
          'radiusTL': morphBounds.radius.topLeft.x,
          'radiusTR': morphBounds.radius.topRight.x,
          'radiusBR': morphBounds.radius.bottomRight.x,
          'radiusBL': morphBounds.radius.bottomLeft.x,
          'opacity': opacity,
          'inView': bounds.overlaps(view) ? 1 : 0,
        },
      );
    }

    numbers.add(
      calmSwitch.engines,
      frame: frame,
      time: timeMs(),
      drawnOf: (node) => recordedNodes.contains(node)
          ? tracks[node]?.samples.last.drawn
          : null,
    );

    if (checkCost) {
      final root = boundaryKey.currentContext;
      if (root is Element) {
        final seenThisFrame = Set<RenderOpacity>.identity();

        void visitOpacity(Element element, GerakNode? enclosingNode) {
          final widget = element.widget;
          final nextNode = widget is Moved ? widget.node : enclosingNode;
          if (element is RenderObjectElement) {
            final render = element.renderObject;
            if (render is RenderOpacity &&
                render.attached &&
                seenThisFrame.add(render)) {
              final opacity = render.opacity;
              final area = render.hasSize
                  ? render.size.width * render.size.height
                  : 0.0;
              final track = nextNode == null ? null : tracks[nextNode];
              final base =
                  track?.base ??
                  (nextNode == null
                      ? 'RenderOpacity'
                      : (nextNode.name.isEmpty ? 'node' : nextNode.name));
              final name = track?.name ?? base;
              final label = track?.label ?? name;
              final tracker = opacityTrackers.putIfAbsent(
                render,
                () => _OpacityTracker(name: name, base: base, label: label),
              );
              tracker
                ..name = name
                ..base = base
                ..label = label;
              if (opacity > 0.001 &&
                  opacity < 0.999 &&
                  area >= costlyOpacityArea) {
                tracker.streak += 1;
                if (tracker.streak > tracker.maxStreak) {
                  tracker.maxStreak = tracker.streak;
                }
                if (area > tracker.maxArea) {
                  tracker.maxArea = area;
                }
              } else {
                tracker.streak = 0;
              }
            }
          }
          // Only what is painted: not a page that an opaque route covers whole.
          element.debugVisitOnstageChildren(
            (child) => visitOpacity(child, nextNode),
          );
        }

        visitOpacity(root, null);

        final base = boundaryKey.currentContext!.findRenderObject()!;
        final view = Offset.zero & size;
        final drawn = Set<RenderParagraph>.identity();
        // The nodes whose size changed since the last frame.
        final resized = Set<GerakNode>.identity();
        void visitText(Element element, List<GerakNode> nodes) {
          final widget = element.widget;
          // Drawn from a picture, whatever size it is shown at.
          if (widget is Snapshot ||
              widget is SnapshotWidget && widget.controller.allowSnapshotting ||
              widget is AsPicture &&
                  (element.renderObject! as RenderAsPicture).showsPicture) {
            return;
          }
          var inside = nodes;
          if (widget is Moved) {
            inside = [...nodes, widget.node];
          }
          if (element is RenderObjectElement) {
            final render = element.renderObject;
            if (render is RenderOpacity && render.opacity == 0 ||
                render is RenderAnimatedOpacity && render.opacity.value == 0 ||
                render is RenderAsPicture && render.opacity == 0) {
              return;
            }
            if (render is RenderParagraph &&
                render.attached &&
                render.hasSize) {
              final shown = MatrixUtils.transformRect(
                render.getTransformTo(base),
                Offset.zero & render.size,
              );
              if (shown.overlaps(view)) {
                drawn.add(render);
                final style = render.text.style;
                final font = render.textScaler.scale(style?.fontSize ?? 14);
                textSizes
                    .putIfAbsent(render, _TextSizes.new)
                    .add(
                      (_drawnScale(render, base), (font * _sizeSteps).round()),
                      () => inside.where(resized.contains).firstOrNull,
                      () => render.text.toPlainText(includePlaceholders: false),
                    );
              }
            }
          }
          if (widget is Moved) {
            final box = element.findRenderObject();
            if (box is RenderBox && box.hasSize) {
              final scale = _drawnScale(_drawnBox(element) ?? box, base);
              final before = nodeScales[widget.node];
              nodeScales[widget.node] = scale;
              if (before != null && before != scale) resized.add(widget.node);
            }
          }
          element.debugVisitOnstageChildren(
            (child) => visitText(child, inside),
          );
        }

        visitText(root, const []);
        for (final MapEntry(key: text, value: sizes) in textSizes.entries) {
          if (!drawn.contains(text)) sizes.hide();
        }
        for (final MapEntry(key: render, value: tracker)
            in opacityTrackers.entries) {
          if (!seenThisFrame.contains(render)) {
            tracker.streak = 0;
          }
        }
      }
    }
  }

  // Holds each picture against the last one of the same box.
  Future<void> comparePictures() async {
    if (picturesTaken.isEmpty) return;
    final taken = [...picturesTaken];
    picturesTaken.clear();
    await tester.runAsync(() async {
      for (final (box, picture) in taken) {
        final bytes = await picture.toByteData();
        final tracker = pictureTrackers.putIfAbsent(box, () {
          final creator = box.debugCreator;
          return _PictureTracker(
            (creator is DebugCreator
                    ? _namedAbove(creator.element, '')
                    : null) ??
                'Snapshot',
          );
        });
        if (bytes != null) {
          tracker.add(
            picture.width,
            picture.height,
            bytes.buffer.asUint32List(
              bytes.offsetInBytes,
              bytes.lengthInBytes ~/ 4,
            ),
          );
        }
        picture.dispose();
      }
    });
  }

  Future<Uint8List> look() async {
    final image = await captureBoundaryImage(tester, boundaryKey);
    final pixels = await pixelBytes(tester, image);
    image.dispose();
    return pixels;
  }

  /// Looks for work that can't be seen. Both checks look at one picture of the page, taken if needed.
  Future<void> watchCost({required bool touched}) async {
    final page = boundaryKey.currentContext! as Element;
    Uint8List? pixels;
    Future<Uint8List> lookOnce() async => pixels ??= await look();
    await sameBuilds?.sample(
      page.renderObject!,
      size,
      timeMs: timeMs(),
      touched: touched,
      look: lookOnce,
    );
    await hiddenPaints?.sample(tester, page, size, look: lookOnce);
  }

  /// Shows the next frame and takes note of it. It is [touched] when a step of the script just did
  /// something to the page.
  Future<void> pumpFrame({bool touched = false}) async {
    frame += 1;
    final target = startMicros + (frame * frameMicros).round();
    final now = fakeNowMicros(tester);
    await tester.pump(Duration(microseconds: math.max(0, target - now)));
    takeErrors();
    record();
    await comparePictures();
    await watchCost(touched: touched);
  }

  Future<void> frames(double ms) async {
    final count = (ms / (1000 / fps)).round();
    for (var i = 0; i < count; i += 1) {
      await pumpFrame();
    }
  }

  void checkOverText() {
    final root = boundaryKey.currentContext?.findRenderObject();
    if (root == null) return;
    final order = <RenderObject, int>{};
    final paragraphs = <RenderParagraph>[];
    final solids = <RenderBox, BorderRadius>{};
    void visit(RenderObject object) {
      order[object] = order.length;
      if (object is RenderParagraph && object.attached && object.hasSize) {
        paragraphs.add(object);
      } else if (_solidCorners(object) case final corners?) {
        solids[object as RenderBox] = corners;
      }
      object.visitChildren(visit);
    }

    visit(root);
    // Where each paragraph can be seen, and the solid boxes painted after it that could hide it.
    final seen = <RenderParagraph, Rect?>{
      for (final paragraph in paragraphs) paragraph: _visibleRect(paragraph),
    };
    final solidRects = <RenderBox, Rect?>{};
    Rect? solidRect(RenderBox solid) =>
        solidRects.putIfAbsent(solid, () => _visibleRect(solid));
    for (final element in find.byType(Moved, skipOffstage: false).evaluate()) {
      if ((element.widget as Moved).mirror) continue;
      final node = (element.widget as Moved).node;
      final track = tracks[node];
      if (track == null || !node.state.isShown) continue;
      if (!track.moved || !track.restingAt(frame)) continue;
      if (_allowed(allowOverlap, track)) continue;
      final box = _morphBoxOf(element, node) ?? _drawnBox(element);
      final boxOrder = box == null ? null : order[box];
      if (box == null || boxOrder == null) continue;
      final boxOpacity = _effectiveOpacity(box);
      if (boxOpacity < 0.1) continue;
      // The part of the node that shows, cut by its own clips (a list's edge, a card it sits in).
      // Upright, so a node that spins in place doesn't sweep its box's corners over its
      // neighbours.
      final drawn = _visibleRect(box, unturned: true);
      if (drawn == null) continue;
      // A node completely hidden beneath an opaque solid painted after it cannot be seen at all.
      final occluded = solids.entries.any((entry) {
        final solid = entry.key;
        final solidOrder = order[solid] ?? 0;
        if (solidOrder <= boxOrder) return false;
        if (identical(solid, box) || _isInside(solid, box)) return false;
        if (_effectiveOpacity(solid) < 0.99) return false;
        final rect = solidRect(solid);
        return rect != null &&
            _covers(
              rect,
              entry.value,
              solid.getTransformTo(null).getMaxScaleOnAxis(),
              drawn,
            );
      });
      if (occluded) continue;
      // An opaque full-viewport curtain (such as a launch/loading cover) intentionally hides the
      // screen behind it rather than accidentally resting over a background label.
      final fullScreenCover =
          boxOpacity >= 0.99 &&
          solids.entries.any((entry) {
            final solid = entry.key;
            if (!identical(solid, box) && !_isInside(solid, box)) return false;
            if (_effectiveOpacity(solid) < 0.99) return false;
            final rect = solidRect(solid);
            return rect != null &&
                _covers(
                  rect,
                  entry.value,
                  solid.getTransformTo(null).getMaxScaleOnAxis(),
                  view,
                );
          });
      if (fullScreenCover) continue;
      for (final paragraph in paragraphs) {
        final text = paragraph.text.toPlainText().trim();
        if (text.isEmpty || _isInside(paragraph, box)) continue;
        final paragraphOrder = order[paragraph] ?? 0;
        if (paragraphOrder > boxOrder) continue;
        // Text that is hidden, offstage or clipped away is not covered by anything.
        final textRect = seen[paragraph];
        if (textRect == null) continue;
        final overlap = drawn.intersect(textRect);
        if (overlap.width <= 0 || overlap.height <= 0) continue;
        // Text under a solid surface painted between it and the node, such as a page pushed
        // over it, cannot be seen there either, but at the surface's rounded corners.
        final hidden = solids.entries.any((entry) {
          final solid = entry.key;
          final solidOrder = order[solid] ?? 0;
          if (solidOrder <= paragraphOrder) return false;
          if (identical(solid, box) || _isInside(solid, box)) return false;
          if (_effectiveOpacity(solid) < 0.99) return false;
          final rect = solidRect(solid);
          return rect != null &&
              _covers(
                rect,
                entry.value,
                solid.getTransformTo(null).getMaxScaleOnAxis(),
                overlap,
              );
        });
        if (hidden) continue;
        // A share of the smaller of the two, so a node over one word of a long line counts.
        final smaller = math.min(
          textRect.width * textRect.height,
          drawn.width * drawn.height,
        );
        if (overlap.width * overlap.height < 0.2 * smaller) continue;
        final shown = text.length > 24 ? '${text.substring(0, 24)}…' : text;
        if (!track.reportedOver.add(shown)) continue;
        final nowMs = timeMs();
        final message =
            'held over text: ${track.label} rests over "$shown" at ${at()}; move its path or the '
            'text, or pass "${track.base}" in allowOverlap if it is meant';
        structuredFindings.add(
          HeldOverTextFinding(
            label: track.label,
            base: track.base,
            text: shown,
            at: nowMs,
            message: message,
          ),
        );
      }
    }
  }

  /// The label of the smallest tracked node that is drawn at [point].
  String? drawnAt(Offset point) {
    String? label;
    var least = double.infinity;
    for (final element in find.byType(Moved).evaluate()) {
      final box = _drawnBox(element);
      final track = tracks[(element.widget as Moved).node];
      if (box == null || track == null) continue;
      final drawn = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      final area = drawn.width * drawn.height;
      if (area >= least || !drawn.contains(point)) continue;
      least = area;
      label = track.label;
    }
    return label;
  }

  // Holds the page against the same page with everything on it built and painted anew, as a hot
  // reload does it: what nobody told to paint again shows something old until then. The time stands
  // still meanwhile.
  Future<void> compareBuiltAnew() async {
    final page = boundaryKey.currentContext?.findRenderObject();
    if (!checkRepaints || page == null) return;
    await loadImages(tester);
    // What shows a picture of something has the new one a frame later: here, and below.
    await tester.pump();
    final shown = await look();
    tester.binding.buildOwner!.reassemble(tester.binding.rootElement!);
    page.reassemble();
    await tester.pump();
    await tester.pump();
    takeErrors();
    // These were taken for this alone, and say nothing of what the app costs.
    for (final (_, picture) in picturesTaken) {
      picture.dispose();
    }
    picturesTaken.clear();
    sameBuilds?.forget();
    final where = differenceBetween(
      shown,
      await look(),
      size.width.ceil(),
      loosely: true,
    )?.bounds;
    if (where == null) return;
    final label = drawnAt(where.center);
    if (!oldPictures.add(label)) return;
    final now = timeMs();
    structuredFindings.add(
      OldPictureFinding(
        label: label,
        where: where,
        at: now,
        message:
            'old picture: ${label ?? 'the page'} shows something old at ${at()}: with everything '
            'built and painted anew it looks different in the ${formatNumber(where.width)} x '
            '${formatNumber(where.height)} px at ${formatNumber(where.left)}, '
            '${formatNumber(where.top)}; tell what is painted or built there when to do it again',
      ),
    );
  }

  Future<void> capture(String label) async {
    if (atFrame case final draw?) {
      await draw(label);
      takeErrors();
    }
    if (sheet == null) return;
    captured.add(
      CapturedFrame(
        await captureBoundaryImage(tester, boundaryKey),
        '$label · ${at()}',
      ),
    );
  }

  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  setViewPadding(tester, padding);
  FrameClock.debugNowOverride = () => fakeNowMicros(tester) / 1000;
  final previousObserver = EngineObserver.debugObserver;
  // Where motion was reduced: from after the first frame number to the second, or to the end.
  final calmSpans = <(int, int?)>[if (calm) (-1, null)];
  double? calmSinceClockMs;
  bool isCalmFrame(int at) => calmSpans.any(
    (span) => at > span.$1 && at <= (span.$2 ?? double.infinity),
  );
  final dropped = <(double, DroppedKeys)>[];
  final observer = _SceneEngineObserver(
    calm: calmSwitch,
    dropped: (event) => dropped.add((timeMs(), event)),
    previous: previousObserver,
  );
  EngineObserver.debugObserver = observer;
  if (checkCost) {
    debugOnSnapshotTaken = (box, picture) =>
        picturesTaken.add((box, picture.clone()));
    sameBuilds!.attach();
  }
  try {
    if (loadFonts) await loadSdkFonts(tester);
    final child = app();
    final rootApp = calm || script.steps.any((step) => step is CalmStep)
        ? calmSwitch.wrap(tester, child)
        : child;
    await tester.pumpWidget(captureBoundary(boundaryKey, rootApp));
    sameBuilds?.forget();
    startMicros = fakeNowMicros(tester);
    takeErrors();
    record();

    for (final step in script.steps) {
      switch (step) {
        case TapStep(:final target):
          final found = target.finder.hitTestable();
          if (found.evaluate().isEmpty) {
            errors.add('tap at ${at()}: no widget to tap with $target');
            continue;
          }
          await tester.tapAt(tester.getCenter(found.first));
          await pumpFrame(touched: true);
        case DragStep(:final target, :final by, :final ms):
          final found = target.finder.hitTestable();
          if (found.evaluate().isEmpty) {
            errors.add('drag at ${at()}: no widget to drag with $target');
            continue;
          }
          final gesture = await tester.startGesture(
            tester.getCenter(found.first),
          );
          final count = math.max(1, (ms / (1000 / fps)).round());
          for (var i = 0; i < count; i += 1) {
            await gesture.moveBy(by / count.toDouble());
            await pumpFrame(touched: true);
          }
          await gesture.up();
          await pumpFrame(touched: true);
        case FlingStep(:final target, :final by, :final speed):
          final found = target.finder.hitTestable();
          if (found.evaluate().isEmpty) {
            errors.add('fling at ${at()}: no widget to fling with $target');
            continue;
          }
          if (!by.isFinite ||
              by == Offset.zero ||
              !speed.isFinite ||
              speed <= 0) {
            errors.add(
              'fling at ${at()}: "by" must be non-zero and "speed" above 0',
            );
            continue;
          }
          final count = flingMoveCount(by, speed, fps);
          final stepOffset = by / count.toDouble();
          Duration pointerTime() =>
              Duration(microseconds: fakeNowMicros(tester) - startMicros);
          final gesture = await tester.createGesture();
          await gesture.down(
            tester.getCenter(found.first),
            timeStamp: pointerTime(),
          );
          await pumpFrame(touched: true);
          for (var i = 0; i < count; i += 1) {
            await gesture.moveBy(stepOffset, timeStamp: pointerTime());
            if (i < count - 1) await pumpFrame(touched: true);
          }
          await gesture.up(timeStamp: pointerTime());
          await pumpFrame(touched: true);
        case TypeStep(:final target, :final text, :final ms):
          final field = typingField(target);
          if (field == null) {
            errors.add(
              'type at ${at()}: no text field to type in with $target',
            );
            continue;
          }
          final base = await startTyping(tester, field);
          await pumpFrame(touched: true);
          final count = math.max(1, (ms / (1000 / fps)).round());
          var shown = '';
          for (final typed in typedByFrame(text, count)) {
            if (typed != shown) {
              tester.testTextInput.enterText(base + typed);
              shown = typed;
            }
            await pumpFrame(touched: true);
          }
        case HoldStep(:final target, :final ms, :final by, :final moveMs):
          final found = target.finder.hitTestable();
          if (found.evaluate().isEmpty) {
            errors.add('hold at ${at()}: no widget to hold with $target');
            continue;
          }
          final gesture = await tester.startGesture(
            tester.getCenter(found.first),
          );
          await frames(ms);
          if (by != Offset.zero) {
            final count = math.max(1, (moveMs / (1000 / fps)).round());
            for (var i = 0; i < count; i += 1) {
              await gesture.moveBy(by / count.toDouble());
              await pumpFrame(touched: true);
            }
          }
          await gesture.up();
          await pumpFrame(touched: true);
        case WaitStep(:final ms):
          await frames(ms);
          checkOverText();
        case CalmStep(:final on):
          if (on != calmSwitch.on) {
            if (on) {
              calmSpans.add((frame, null));
              calmSinceClockMs = fakeNowMicros(tester) / 1000;
            } else {
              calmSpans.last = (calmSpans.last.$1, frame);
            }
            calmSwitch.on = on;
          }
          await pumpFrame(touched: true);
        case FrameStep(:final label):
          await capture(label);
      }
      await compareBuiltAnew();
    }

    Iterable<String> numbersMoving() => [
      for (final node in numbers.movingAt(frame))
        if (nameOf(node) case (:final name, :final base)
            when !_allowedName(idle, name, base))
          name,
    ];

    final stillMoving = <String>{};
    final settleFrames = (script.settle / (1000 / fps)).round();
    var quiet = 0;
    for (var i = 0; i < settleFrames && quiet < 10; i += 1) {
      await pumpFrame();
      final moving = tracks.values.any(
        (t) =>
            !isIdle(t) &&
            t.samples.length > 1 &&
            t.samples.last.frame == frame &&
            t.samples[t.samples.length - 2].frame == frame - 1 &&
            (_distance(
                      t.samples[t.samples.length - 2].drawn,
                      t.samples.last.drawn,
                    ) >
                    0.01 ||
                _sizeDistance(
                      t.samples[t.samples.length - 2].drawn,
                      t.samples.last.drawn,
                    ) >
                    0.01 ||
                _radiusDistance(
                      t.samples[t.samples.length - 2].drawn,
                      t.samples.last.drawn,
                    ) >
                    0.01 ||
                _opacityStep(
                      t.samples[t.samples.length - 2].drawn,
                      t.samples.last.drawn,
                    ) >
                    0.001),
      );
      quiet = moving || numbersMoving().isNotEmpty ? 0 : quiet + 1;
    }
    if (quiet < 10) {
      for (final track in tracks.values) {
        if (!isIdle(track) &&
            !track.restingAt(frame) &&
            track.samples.lastOrNull?.frame == frame) {
          stillMoving.add(track.name);
        }
      }
      stillMoving.addAll(numbersMoving());
    }
    await compareBuiltAnew();
    checkOverText();
    for (final (at, event) in dropped) {
      final track = tracks[event.node];
      final node = event.node;
      final base =
          track?.base ??
          (node is GerakNode && node.name.isNotEmpty ? node.name : '$node');
      if (_allowedName(allowDroppedKeys, track?.name ?? base, base)) continue;
      final label = track?.label ?? base;
      structuredFindings.add(
        DroppedKeysFinding(
          label: label,
          move: event.move,
          keys: event.keys.toList(),
          calm: event.calm,
          at: at,
          message:
              'dropped keys: $label had its move "${event.move}" stop returning '
              '${event.keys.join(', ')} at ${formatNumber(at)} ms'
              '${event.calm ? ' under reduced motion' : ''}, which leaves them at a value the move '
              'did not choose; return the same keys every time, also when calm, or pass "$base" in '
              'allowDroppedKeys',
        ),
      );
    }
    if (calmSpans.isNotEmpty) {
      _checkReducedTravel(
        tracks.values,
        isCalmFrame,
        allowReducedTravel,
        structuredFindings,
      );
      _checkAutoMotion(
        tracks: tracks,
        engines: calmSwitch.on ? observer.engines : const {},
        isCalmFrame: isCalmFrame,
        calmSinceClockMs: calmSinceClockMs,
        allowAutoMotion: allowAutoMotion,
        clockNowMs: fakeNowMicros(tester) / 1000,
        startClockMs: startMicros / 1000,
        sceneTimeMs: timeMs(),
        out: structuredFindings,
      );
    }

    final awakeNodes = <String>[];
    for (final engine in observer.engines) {
      if (engine.disposed) continue;
      for (final el in engine.inspectAll()) {
        if (!el.awake) continue;
        final Object? rawNode = el.node;
        if (rawNode is GerakNode) {
          final track = tracks[rawNode];
          final base =
              track?.base ?? (rawNode.name.isEmpty ? 'node' : rawNode.name);
          final name = track?.name ?? base;
          if (_allowedName(idle, name, base)) continue;
          awakeNodes.add(track?.label ?? name);
        } else {
          final label = rawNode == null ? 'element#${el.id}' : '$rawNode';
          if (idle.contains(label)) continue;
          awakeNodes.add(label);
        }
      }
    }
    final awakeAtRest = awakeNodes.length;
    if (checkCost) {
      for (final tracker in opacityTrackers.values) {
        if (tracker.maxStreak > costlyOpacityFrames &&
            !_allowedName(allowCostlyOpacity, tracker.name, tracker.base) &&
            !allowCostlyOpacity.contains(tracker.label)) {
          structuredFindings.add(
            CostlyOpacityFinding(
              label: tracker.label,
              frames: tracker.maxStreak,
              area: tracker.maxArea,
              message:
                  'costly opacity: ${tracker.label} held fractional opacity over '
                  '${formatNumber(tracker.maxArea)} px² for ${tracker.maxStreak} consecutive '
                  'frames (limit $costlyOpacityFrames); use fadeScope or selfFade, or pass '
                  '"${tracker.base}" in allowCostlyOpacity',
            ),
          );
        }
      }
      final resizedTexts = <GerakNode?, (int, int, String)>{};
      for (final sizes in textSizes.values) {
        if (sizes.most <= maxTextSizes) continue;
        final words = sizes.words;
        final (most, letters, first) =
            resizedTexts[sizes.by] ?? (0, 0, words.trim());
        resizedTexts[sizes.by] = (
          math.max(most, sizes.most),
          letters + words.replaceAll(RegExp(r'\s'), '').length,
          first,
        );
      }
      for (final MapEntry(key: node, value: (sizes, letters, first))
          in resizedTexts.entries) {
        if (letters < resizedTextLetters) continue;
        final track = tracks[node];
        final name = track?.name ?? 'text';
        final base = track?.base ?? name;
        final label = track?.label ?? name;
        if (_allowedName(allowResizedText, name, base)) continue;
        final start = first.length > 24
            ? '${first.substring(0, 24)}...'
            : first;
        structuredFindings.add(
          ResizedTextFinding(
            label: label,
            sizes: sizes,
            letters: letters,
            text: start,
            message:
                'resized text: $label drew $letters letters ("$start") at $sizes sizes in one '
                'move (limit $maxTextSizes), and a phone draws each letter again for every size; '
                'keep its size, scale a picture of it (Snapshot, or RouteMotion.picture on a '
                'page), or pass "$base" in allowResizedText',
          ),
        );
      }
      for (final tracker in pictureTrackers.values) {
        if (tracker.same <= maxSamePictures ||
            _allowedName(allowSamePictures, tracker.label, tracker.label)) {
          continue;
        }
        structuredFindings.add(
          SamePictureFinding(
            label: tracker.label,
            times: tracker.same,
            width: tracker.width,
            height: tracker.height,
            message:
                'same picture: ${tracker.label} had its ${tracker.width} x ${tracker.height} px '
                'picture taken again ${tracker.same} times with nothing changed (limit '
                '$maxSamePictures); keep the widget it pictures so it does not rebuild, or pass '
                '"${tracker.label}" in allowSamePictures',
          ),
        );
      }
      structuredFindings
        ..addAll(sameBuilds!.findings())
        ..addAll(hiddenPaints!.findings());
      if (awakeAtRest > maxAwakeAtRest) {
        structuredFindings.add(
          AwakeAtRestFinding(
            awakeCount: awakeAtRest,
            maxAllowed: maxAwakeAtRest,
            nodes: awakeNodes,
            message:
                'awake at rest: $awakeAtRest '
                '${awakeAtRest == 1 ? 'element' : 'elements'} remained awake after settle '
                '(max $maxAwakeAtRest): ${awakeNodes.join(', ')}; stop infinite runs when '
                'idle or pass their names in idle',
          ),
        );
      }
    }

    if (sheet != null && captured.isEmpty) await capture('end');
    if (sheet != null) await writeSheet(tester, captured, sheet);

    final jumps = <String>[
      for (final track in tracks.values) ..._jumpsOf(track),
      ...numbers.jumps(
        labelOf: (node) => tracks[node]?.label ?? nameOf(node).name,
        allowed: (node, key) {
          final (:name, :base) = nameOf(node);
          return _allowedName(allowNumberJumps, name, base) ||
              allowNumberJumps.contains('$base.$key');
        },
      ),
    ];
    final moved = tracks.values.where((t) => t.moved).length;
    if (tracks.isEmpty && numbers.isEmpty) {
      errors.add('followed no node: the app showed nothing gerak moves');
    }
    final warnings = <String>[];
    final warned = <String>{};
    for (final MapEntry(key: node, value: (:written, :shown)) in seen.entries) {
      final name = node.name.isEmpty ? 'node' : node.name;
      if (!written && warned.add('no element $name')) {
        warnings.add(
          'no element: the engine never wrote $name, so gerak does not move it; give it an '
          'element, even one that holds still',
        );
      } else if (!shown && warned.add('never shown $name')) {
        warnings.add(
          'never shown: $name was kept or removed the whole check, so its Moved stayed offstage '
          'and finders skip it',
        );
      }
    }
    final findings = [for (final f in structuredFindings) f.message];
    return SceneReport(
      clean: errors.isEmpty && jumps.isEmpty && findings.isEmpty,
      errors: errors,
      nodes: tracks.length,
      moved: moved,
      jumps: jumps,
      findings: findings,
      structuredFindings: structuredFindings,
      cues: List.of(observer.cues),
      awakeAtRest: awakeAtRest,
      stillMoving: [...stillMoving],
      warnings: warnings,
      frames: frame + 1,
      sheet: sheet,
    );
  } finally {
    sameBuilds?.detach();
    debugOnSnapshotTaken = null;
    for (final (_, picture) in picturesTaken) {
      picture.dispose();
    }
    // The app's engines outlive its widgets: unmount it and drop the frames they still asked for.
    await tester.pumpWidget(const SizedBox.shrink());
    FrameClock.debugCancelPending();
    FrameClock.debugNowOverride = null;
    EngineObserver.debugObserver = previousObserver;
    for (final shot in captured) {
      shot.image.dispose();
    }
  }
}

const Leap _position = (
  distance: _distance,
  floor: 2,
  jumps: 'drawn position jumps',
  blinks: 'is drawn somewhere else for one frame',
  unit: ' px',
);

const Leap _size = (
  distance: _sizeDistance,
  floor: 2,
  jumps: 'drawn size jumps',
  blinks: 'drawn size blinks for one frame',
  unit: ' px',
);

const Leap _radius = (
  distance: _radiusDistance,
  floor: 2,
  jumps: 'drawn radius jumps',
  blinks: 'drawn radius blinks for one frame',
  unit: ' px',
);

List<String> _jumpsOf(_Track track) {
  final runs = unbrokenRuns(track.samples);
  return [
    for (final leap in const [_position, _size, _radius])
      ...leapsIn(track.label, runs, leap),
  ];
}

/// Checks each tracked node's continuous non-cut runs for translation, rotation, or scale
/// exceeding reduced-motion thresholds (`> 8 px`, `> 15 deg`, `> 10%`).
void _checkReducedTravel(
  Iterable<_Track> tracks,
  bool Function(int frame) isCalmFrame,
  Set<String> allowReducedTravel,
  List<SceneFinding> out,
) {
  for (final track in tracks) {
    if (_allowed(allowReducedTravel, track)) continue;
    var maxTranslation = 0.0;
    var maxRotation = 0.0;
    var maxScale = 0.0;
    double? violatedAt;
    for (final run in unbrokenRuns(track.samples)) {
      _Sample? origin;
      for (final s in run) {
        final visible =
            (s.drawn['opacity'] ?? 1) >= 0.05 && s.drawn['inView'] != 0;
        if (!visible || !isCalmFrame(s.frame)) {
          origin = null;
          continue;
        }
        if (origin == null) {
          origin = s;
          continue;
        }
        final dx = s.poseX - origin.poseX;
        final dy = s.poseY - origin.poseY;
        final translation = math.sqrt(dx * dx + dy * dy);
        final rotation = math.max(
          (s.poseRotate - origin.poseRotate).abs(),
          math.max(
            (s.poseRotateX - origin.poseRotateX).abs(),
            (s.poseRotateY - origin.poseRotateY).abs(),
          ),
        );
        final scale = math.max(
          (s.poseScaleX - origin.poseScaleX).abs(),
          (s.poseScaleY - origin.poseScaleY).abs(),
        );
        if (translation > maxTranslation) maxTranslation = translation;
        if (rotation > maxRotation) maxRotation = rotation;
        if (scale > maxScale) maxScale = scale;
        if (violatedAt == null &&
            (translation > 8.0 || rotation > 15.0 || scale > 0.10)) {
          violatedAt = s.time;
        }
      }
    }
    if (violatedAt != null) {
      final details = <String>[
        if (maxTranslation > 8.0) 'moved ${formatNumber(maxTranslation)} px',
        if (maxRotation > 15.0) 'rotated ${formatNumber(maxRotation)} deg',
        if (maxScale > 0.10) 'scaled by ${formatNumber(maxScale)}',
      ];
      out.add(
        ReducedTravelFinding(
          label: track.label,
          at: violatedAt,
          translationPx: maxTranslation,
          rotationDeg: maxRotation,
          scaleDelta: maxScale,
          message:
              'reduced travel: ${track.label} ${details.join(', ')} under reduced motion '
              'at ${formatNumber(violatedAt)} ms; honour MotionPolicy.reduced with a fade, '
              'cut, or <= 8 px / <= 15 deg / <= 10% scale',
        ),
      );
    }
  }
}

const _reactiveBindings = {'onValue', 'valueAsPose', 'follow', 'derived'};

/// Checks for WCAG 2.2.2 continuous auto-playing motion exceeding 5 seconds under calm mode.
void _checkAutoMotion({
  required Map<GerakNode, _Track> tracks,
  required Set<InspectableEngine> engines,
  required bool Function(int frame) isCalmFrame,
  required double? calmSinceClockMs,
  required Set<String> allowAutoMotion,
  required double clockNowMs,
  required double startClockMs,
  required double sceneTimeMs,
  required List<SceneFinding> out,
}) {
  final reportedNodes = Set<GerakNode>.identity();
  for (final MapEntry(key: node, value: track) in tracks.entries) {
    if (_allowed(allowAutoMotion, track)) continue;
    double? streakStart;
    var restFrames = 0;
    var maxDuration = 0.0;
    for (var i = 1; i < track.samples.length; i += 1) {
      final prev = track.samples[i - 1];
      final curr = track.samples[i];
      final frameGap = curr.frame - prev.frame;
      if (frameGap > 3 ||
          !isCalmFrame(prev.frame) ||
          !isCalmFrame(curr.frame)) {
        streakStart = null;
        restFrames = 0;
        continue;
      }
      if (frameGap > 1) {
        restFrames += frameGap - 1;
        if (restFrames >= 3) {
          streakStart = null;
          restFrames = 0;
        }
      }
      final rotDelta = math.max(
        (curr.poseRotate - prev.poseRotate).abs(),
        math.max(
          (curr.poseRotateX - prev.poseRotateX).abs(),
          (curr.poseRotateY - prev.poseRotateY).abs(),
        ),
      );
      final scaleDelta = math.max(
        (curr.poseScaleX - prev.poseScaleX).abs(),
        (curr.poseScaleY - prev.poseScaleY).abs(),
      );
      final moving =
          _distance(prev.drawn, curr.drawn) > 0.01 ||
          _sizeDistance(prev.drawn, curr.drawn) > 0.01 ||
          _radiusDistance(prev.drawn, curr.drawn) > 0.01 ||
          _opacityStep(prev.drawn, curr.drawn) > 0.001 ||
          rotDelta > 0.01 ||
          scaleDelta > 0.001;
      if (moving) {
        streakStart ??= prev.time;
        restFrames = 0;
        final duration = curr.time - streakStart;
        if (duration > maxDuration) maxDuration = duration;
      } else if (streakStart != null) {
        restFrames += 1;
        if (restFrames >= 3) {
          streakStart = null;
          restFrames = 0;
        }
      }
    }
    if (maxDuration > 5000.0) {
      reportedNodes.add(node);
      out.add(
        AutoMotionFinding(
          label: track.label,
          durationMs: maxDuration,
          message:
              'auto motion: ${track.label} kept moving for ${formatNumber(maxDuration)} ms '
              'under reduced motion (limit 5000 ms); pause or stop it under MotionPolicy.reduced, '
              'or pass "${track.base}" in allowAutoMotion',
        ),
      );
    }
  }

  for (final engine in engines) {
    if (engine.disposed) continue;
    final stats = engine.stats();
    for (final el in engine.inspectAll()) {
      if (!el.awake) continue;
      final Object? rawNode = el.node;
      if (rawNode is! GerakNode) continue;
      if (reportedNodes.contains(rawNode)) continue;
      final track = tracks[rawNode];
      final base =
          track?.base ?? (rawNode.name.isEmpty ? 'node' : rawNode.name);
      final name = track?.name ?? base;
      if (_allowedName(allowAutoMotion, name, base)) continue;
      var maxElapsed = 0.0;
      for (final run in el.runs) {
        if (run.state != RunStatus.running) continue;
        if (_reactiveBindings.contains(run.move)) continue;
        final nowMs =
            stats.tickCount > 0 && stats.lastTickAt < startClockMs - 1000
            ? stats.lastTickAt
            : (run.at >= startClockMs - 1000
                  ? math.max(stats.lastTickAt, clockNowMs)
                  : (stats.tickCount > 0 ? stats.lastTickAt : sceneTimeMs));
        // Only what it ran since motion was reduced counts.
        final elapsed = math.min(
          nowMs - run.at,
          calmSinceClockMs == null
              ? double.infinity
              : clockNowMs - calmSinceClockMs,
        );
        if (elapsed > maxElapsed) maxElapsed = elapsed;
      }
      if (maxElapsed > 5000.0) {
        reportedNodes.add(rawNode);
        final label = track?.label ?? name;
        out.add(
          AutoMotionFinding(
            label: label,
            durationMs: maxElapsed,
            message:
                'auto motion: $label kept a run active for ${formatNumber(maxElapsed)} ms '
                'under reduced motion (limit 5000 ms); pause or stop it under '
                'MotionPolicy.reduced, or pass "$base" in allowAutoMotion',
          ),
        );
      }
    }
  }
}

/// Whether [allow] matches [name] or [base], including `prefix *` patterns.
bool _allowedName(Set<String> allow, String name, String base) {
  if (allow.contains(name) || allow.contains(base)) return true;
  for (final entry in allow) {
    if (!entry.endsWith(' *')) continue;
    final stem = entry.substring(0, entry.length - 2);
    if (base == stem || base.startsWith('$stem ')) return true;
  }
  return false;
}

/// Whether [allow] lets [track] pass: by its name, its base name, or a `prefix *` entry.
bool _allowed(Set<String> allow, _Track track) =>
    _allowedName(allow, track.name, track.base);
