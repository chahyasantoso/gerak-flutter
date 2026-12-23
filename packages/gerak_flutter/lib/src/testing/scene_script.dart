import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// How a step finds its widget: by a `ValueKey<String>`, by its text, by its tooltip or by a
/// semantics label.
final class SceneTarget {
  /// How to find the widget: `key`, `text`, `tooltip` or `semantics`.
  final String by;

  /// The key, text, tooltip or label to look for.
  final String value;
  const SceneTarget(this.by, this.value);

  /// A finder for the target.
  Finder get finder => switch (by) {
    'key' => find.byKey(ValueKey<String>(value)),
    'text' => find.text(value),
    'tooltip' => find.byTooltip(value),
    _ => find.bySemanticsLabel(value),
  };

  @override
  String toString() => '$by "$value"';
}

/// One step of a scene script.
sealed class SceneStep {
  const SceneStep();
}

/// Taps the centre of the target.
final class TapStep extends SceneStep {
  /// The widget to tap.
  final SceneTarget target;
  const TapStep(this.target);
}

/// Drags from the target's centre by [by] over [ms], a frame at a time. The finger goes down
/// and moves at once, so a widget's long press never fires; to press and hold, use [HoldStep].
/// A drag of `[0, 0]` is not a hold: it sends a move of zero length, which a
/// `onLongPressMoveUpdate` or pan handler still sees as a move.
final class DragStep extends SceneStep {
  /// The widget to drag from.
  final SceneTarget target;

  /// How far to drag, in logical px.
  final Offset by;

  /// How long the drag lasts.
  final double ms;
  const DragStep(this.target, this.by, this.ms);
}

/// Flicks from the target's centre by [by] at approximately [speed] logical px/s, a frame at a
/// time, releasing immediately after the last move so Flutter's velocity tracker measures the full
/// release speed.
final class FlingStep extends SceneStep {
  /// The widget to fling from.
  final SceneTarget target;

  /// How far to flick, in logical px; must be non-zero.
  final Offset by;

  /// Target release speed in logical px/s; defaults to `1000`.
  final double speed;
  const FlingStep(this.target, this.by, {this.speed = 1000});
}

/// How many move events a [FlingStep] of [by] at [speed] px/s emits at [fps] frames per second.
///
/// Always returns at least `2` so Flutter's velocity tracker receives at least 3 distinct
/// timestamped samples (the initial pointer down plus 2 or more moves).
int flingMoveCount(Offset by, double speed, double fps) {
  if (!by.isFinite || by == Offset.zero) {
    throw RangeError.value(
      by.distance,
      'by',
      'must be a finite non-zero offset',
    );
  }
  if (!speed.isFinite || speed <= 0) {
    throw RangeError.value(speed, 'speed', 'must be a finite number above 0');
  }
  if (!fps.isFinite || fps <= 0) {
    throw RangeError.value(fps, 'fps', 'must be a finite number above 0');
  }
  return math.max(2, ((by.distance / speed) * fps).round());
}

/// Taps the target, then types [text] into it one letter at a time over [ms], a frame at a time,
/// as a person on a keyboard. The text is added after what the field already holds.
final class TypeStep extends SceneStep {
  /// The field to type into, or a widget with one field inside it.
  final SceneTarget target;

  /// What to type.
  final String text;

  /// How long the typing lasts; 60 ms a letter when the script gives none.
  final double ms;
  const TypeStep(this.target, this.text, this.ms);
}

/// Presses the target's centre and holds still for [ms], so a long press fires, then moves the
/// finger by [by] over [moveMs] while still down, if given, and lifts it.
final class HoldStep extends SceneStep {
  /// The widget to press.
  final SceneTarget target;

  /// How long the finger stays still before it moves or lifts.
  final double ms;

  /// How far the finger moves while held, in logical px; zero for none.
  final Offset by;

  /// How long that move lasts.
  final double moveMs;
  const HoldStep(
    this.target,
    this.ms, {
    this.by = Offset.zero,
    this.moveMs = 0,
  });
}

/// Switches reduced motion on or off while the scene runs, as the phone's "Remove animations" setting
/// does with the app open: in the app's `MediaQuery` and on its engines.
final class CalmStep extends SceneStep {
  /// Whether motion is reduced from here on.
  final bool on;
  const CalmStep(this.on);
}

/// Lets [ms] pass, a frame at a time.
final class WaitStep extends SceneStep {
  /// How long to wait.
  final double ms;
  const WaitStep(this.ms);
}

/// Keeps the current frame for the contact sheet, under [label].
final class FrameStep extends SceneStep {
  /// The frame's label on the contact sheet.
  final String label;
  const FrameStep(this.label);
}

/// What the scene check plays: `{"steps": [...], "settle": 3000}`. A step is
/// `{"tap": {"key": "add"}}`, `{"drag": {"text": "Card 1"}, "by": [0, -300], "ms": 300}`,
/// `{"fling": {"key": "list"}, "by": [0, -200], "speed": 1200}`,
/// `{"type": {"key": "name"}, "text": "Back day", "ms": 600}`,
/// `{"hold": {"text": "Card 1"}, "ms": 700, "by": [0, 120], "moveMs": 300}`, `{"wait": 500}`,
/// `{"calm": true}` or `{"frame": "after add"}`; a target is `key`, `text`, `tooltip` or `semantics`.
@immutable
final class SceneScript {
  /// The steps, played in order.
  final List<SceneStep> steps;

  /// The longest wait, in ms, for the scene to come to rest after the last step.
  final double settle;

  const SceneScript(this.steps, {this.settle = 3000});

  /// Reads a script from JSON; a script that does not fit throws a [FormatException] naming the
  /// step.
  factory SceneScript.parse(String json) {
    final Object? raw;
    try {
      raw = jsonDecode(json);
    } on FormatException catch (error) {
      throw FormatException('scene script is not JSON: ${error.message}');
    }
    final Object? stepsRaw = raw is List
        ? raw
        : (raw is Map ? raw['steps'] : null);
    if (stepsRaw is! List) {
      throw const FormatException('scene script: "steps" must be a list');
    }
    final settle = raw is Map ? raw['settle'] ?? 3000 : 3000;
    if (settle is! num || settle <= 0) {
      throw const FormatException(
        'scene script: "settle" must be a number above 0',
      );
    }
    return SceneScript([
      for (var i = 0; i < stepsRaw.length; i += 1) _step(stepsRaw[i], i),
    ], settle: settle.toDouble());
  }
}

SceneStep _step(Object? raw, int index) {
  final where = 'scene script step ${index + 1}';
  if (raw is! Map) throw FormatException('$where must be an object');
  double number(String key, double otherwise) {
    final value = raw[key] ?? otherwise;
    if (value is! num || value < 0) {
      throw FormatException('$where: "$key" must be a number');
    }
    return value.toDouble();
  }

  if (raw.containsKey('tap')) return TapStep(_target(raw['tap'], where));
  if (raw.containsKey('drag')) {
    final by = raw['by'];
    if (by is! List || by.length != 2 || by.any((v) => v is! num)) {
      throw FormatException('$where: "by" must be [dx, dy]');
    }
    return DragStep(
      _target(raw['drag'], where),
      Offset((by[0] as num).toDouble(), (by[1] as num).toDouble()),
      number('ms', 300),
    );
  }
  if (raw.containsKey('fling')) {
    final by = raw['by'];
    if (by is! List ||
        by.length != 2 ||
        by.any((v) => v is! num || !v.isFinite)) {
      throw FormatException('$where: "by" must be a non-zero [dx, dy]');
    }
    final dx = (by[0] as num).toDouble();
    final dy = (by[1] as num).toDouble();
    if (dx == 0 && dy == 0) {
      throw FormatException('$where: "by" must be a non-zero [dx, dy]');
    }
    final speed = raw['speed'] ?? 1000;
    if (speed is! num || !speed.isFinite || speed <= 0) {
      throw FormatException('$where: "speed" must be a number above 0');
    }
    return FlingStep(
      _target(raw['fling'], where),
      Offset(dx, dy),
      speed: speed.toDouble(),
    );
  }
  if (raw.containsKey('type')) {
    final text = raw['text'];
    if (text is! String || text.isEmpty) {
      throw FormatException('$where: "text" must be what to type');
    }
    return TypeStep(
      _target(raw['type'], where),
      text,
      number('ms', 60.0 * text.characters.length),
    );
  }
  if (raw.containsKey('hold')) {
    final by = raw['by'] ?? const [0, 0];
    if (by is! List || by.length != 2 || by.any((v) => v is! num)) {
      throw FormatException('$where: "by" must be [dx, dy]');
    }
    final offset = Offset((by[0] as num).toDouble(), (by[1] as num).toDouble());
    return HoldStep(
      _target(raw['hold'], where),
      number('ms', 700),
      by: offset,
      moveMs: number('moveMs', offset == Offset.zero ? 0 : 300),
    );
  }
  if (raw.containsKey('wait')) return WaitStep(number('wait', 0));
  if (raw.containsKey('calm')) {
    final on = raw['calm'];
    if (on is! bool) {
      throw FormatException('$where: "calm" must be true or false');
    }
    return CalmStep(on);
  }
  if (raw.containsKey('frame')) {
    final label = raw['frame'];
    if (label is! String) {
      throw FormatException('$where: "frame" must be a label');
    }
    return FrameStep(label);
  }
  throw FormatException(
    '$where must have "tap", "drag", "fling", "type", "hold", "wait", "calm" or "frame"',
  );
}

SceneTarget _target(Object? raw, String where) {
  if (raw is Map && raw.length == 1) {
    final MapEntry(:key, :value) = raw.entries.single;
    if (const ['key', 'text', 'tooltip', 'semantics'].contains(key) &&
        value is String) {
      return SceneTarget(key as String, value);
    }
  }
  throw FormatException(
    '$where: a target is {"key" | "text" | "tooltip" | "semantics": "..."}',
  );
}
