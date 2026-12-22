import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' show CueEvent, Engine;

import 'stage.dart';

/// Platform haptic feedback pattern dispatched by [GerakHapticCueSink].
enum GerakHapticKind {
  /// Subtle impact haptic ([HapticFeedback.lightImpact]).
  light,

  /// Moderate impact haptic ([HapticFeedback.mediumImpact]).
  medium,

  /// Pronounced impact haptic ([HapticFeedback.heavyImpact]).
  heavy,

  /// Discrete selection click ([HapticFeedback.selectionClick]).
  selection,

  /// Generic vibration ([HapticFeedback.vibrate]).
  vibrate;

  /// Dispatches the corresponding platform [HapticFeedback] call.
  Future<void> trigger() => switch (this) {
    GerakHapticKind.light => HapticFeedback.lightImpact(),
    GerakHapticKind.medium => HapticFeedback.mediumImpact(),
    GerakHapticKind.heavy => HapticFeedback.heavyImpact(),
    GerakHapticKind.selection => HapticFeedback.selectionClick(),
    GerakHapticKind.vibrate => HapticFeedback.vibrate(),
  };
}

/// Subscribes to [Engine.onCue] and dispatches mapped haptic feedback when motion cues fire.
///
/// When [engine] is omitted, resolves the nearest [GerakStageScope] above this widget.
class GerakHapticCueSink extends StatefulWidget {
  /// Default cue-name to [GerakHapticKind] mapping.
  static const Map<String, GerakHapticKind> defaultMapping = {
    'tick': GerakHapticKind.selection,
    'selection': GerakHapticKind.selection,
    'light': GerakHapticKind.light,
    'tap': GerakHapticKind.light,
    'land': GerakHapticKind.medium,
    'snap': GerakHapticKind.medium,
    'medium': GerakHapticKind.medium,
    'impact': GerakHapticKind.heavy,
    'heavy': GerakHapticKind.heavy,
    'vibrate': GerakHapticKind.vibrate,
  };

  /// The engine whose cues are observed; defaults to [GerakStageScope.of].
  final Engine<Object?>? engine;

  /// Maps cue names to haptic feedback patterns.
  final Map<String, GerakHapticKind> mapping;

  /// Optional callback invoked for every cue fired while [enabled] is true.
  final void Function(CueEvent event)? onCue;

  /// Optional haptic dispatcher override; defaults to [GerakHapticKind.trigger].
  final Future<void> Function(GerakHapticKind kind)? onHaptic;

  /// Whether incoming cues invoke [onCue] and dispatch haptics.
  final bool enabled;

  /// The widget subtree below this sink.
  final Widget child;

  /// Creates a [GerakHapticCueSink] that listens to [engine] (or the ambient [GerakStageScope]).
  const GerakHapticCueSink({
    super.key,
    this.engine,
    this.mapping = defaultMapping,
    this.onCue,
    this.onHaptic,
    this.enabled = true,
    required this.child,
  });

  @override
  State<GerakHapticCueSink> createState() => _GerakHapticCueSinkState();
}

class _GerakHapticCueSinkState extends State<GerakHapticCueSink> {
  Engine<Object?>? _engine;
  void Function()? _unsubscribe;
  bool _initialized = false;

  static Future<void> _defaultHaptic(GerakHapticKind kind) => kind.trigger();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = widget.engine ?? GerakStageScope.of(context).engine;
    _bind(next);
    _initialized = true;
  }

  @override
  void didUpdateWidget(GerakHapticCueSink oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_initialized) return;
    if (!identical(oldWidget.engine, widget.engine)) {
      final next = widget.engine ?? GerakStageScope.of(context).engine;
      _bind(next);
    }
  }

  @override
  void dispose() {
    _unsubscribe?.call();
    _unsubscribe = null;
    _engine = null;
    super.dispose();
  }

  void _bind(Engine<Object?> next) {
    if (identical(_engine, next) && _unsubscribe != null) return;
    _unsubscribe?.call();
    _engine = next;
    _unsubscribe = next.onCue(_handleCue);
  }

  void _handleCue(CueEvent event) {
    if (!widget.enabled) return;
    widget.onCue?.call(event);
    final kind = widget.mapping[event.name];
    if (kind == null) return;
    final dispatch = widget.onHaptic ?? _defaultHaptic;
    unawaited(
      Future<void>.sync(() => dispatch(kind)).catchError((Object _) {}),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
