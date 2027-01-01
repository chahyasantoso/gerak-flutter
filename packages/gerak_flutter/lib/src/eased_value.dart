import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' hide Element;
import 'package:gerak/moves.dart';

import 'owner.dart';
import 'stage.dart';
import 'widget.dart';

/// Eases any value that can be blended, such as a colour, a border or a decoration, as
/// `AnimatedContainer` and `TweenAnimationBuilder` do, but run by gerak on [engine], in the same
/// frame as every other move. When [value] changes it eases there over [ms] from what it shows
/// now, even midway, and [builder] draws each value between. The first build shows [value] at
/// once, unless [from] says where to start.
///
/// [lerp] blends two values, as `Color.lerp` or `ShapeBorder.lerp` do; [EasedValue.color] needs
/// none.
///
/// ```dart
/// EasedValue<Color>.color(
///   engine: stage.engine,
///   value: playing ? look.accent : look.surface,
///   builder: (context, colour, child) => ColoredBox(color: colour, child: child),
///   child: const Icon(Icons.play_arrow),
/// )
/// ```
class EasedValue<T> extends StatefulWidget {
  /// The engine that runs it. When omitted, reads from the nearest [GerakStageScope].
  final Engine<Object?>? engine;

  /// The value to end at.
  final T value;

  /// Where the first build starts, to ease in from there; null starts at [value].
  final T? from;

  /// Blends two values: `a` at 0, `b` at 1.
  final T Function(T a, T b, double t) lerp;

  /// Draws [child] with the value shown now.
  final Widget Function(BuildContext context, T value, Widget? child) builder;

  /// Passed to [builder] unbuilt.
  final Widget? child;

  /// How long each change takes, in ms.
  final double ms;

  /// The curve; default `Eases.cubicInOut`.
  final Ease? ease;

  /// Jumps to each new value instead of easing there, as for reduced motion. When null, follows
  /// [engine]'s [MotionPolicy]; an explicit `true` or `false` overrides it.
  final bool? reduced;

  /// The node's name, for the scene check's findings.
  final String name;

  /// Creates a widget that blends [value] using [lerp] on [engine] and builds with [builder].
  const EasedValue({
    super.key,
    this.engine,
    required this.value,
    required this.lerp,
    required this.builder,
    this.from,
    this.child,
    this.ms = 250,
    this.ease,
    this.reduced,
    this.name = 'eased value',
  });

  /// A colour, blended by `Color.lerp`. When [engine] is omitted, reads from the nearest
  /// [GerakStageScope]. When [reduced] is null, follows the engine's [MotionPolicy].
  static EasedValue<Color> color({
    Key? key,
    Engine<Object?>? engine,
    required Color value,
    required Widget Function(BuildContext context, Color value, Widget? child)
    builder,
    Color? from,
    Widget? child,
    double ms = 250,
    Ease? ease,
    bool? reduced,
    String name = 'eased colour',
  }) => EasedValue<Color>(
    key: key,
    engine: engine,
    value: value,
    lerp: _lerpColor,
    builder: builder,
    from: from,
    ms: ms,
    ease: ease,
    reduced: reduced,
    name: name,
    child: child,
  );

  @override
  State<EasedValue<T>> createState() => _EasedValueState<T>();
}

Color _lerpColor(Color a, Color b, double t) => Color.lerp(a, b, t)!;

/// `t` from 0 to 1 over `ms`, whatever it was: each change blends afresh from what shows, so that it
/// goes back to 0 is no jump.
final _blend = Move<({double ms, Ease ease})>(
  (t, _, p, _) {
    // Held a moment past the end, so a frame that comes late still writes it.
    if (t > p.ms + 40) return null;
    return {'t': p.ease((t / p.ms).clamp(0.0, 1.0))};
  },
  name: 'blend',
  cuts: true,
);

class _EasedValueState<T> extends State<EasedValue<T>>
    with GerakOwner<EasedValue<T>> {
  late final Engine<Object?> _engine;
  // `t` runs from 0 at [_start] to 1 at [_end] for each change.
  late final GerakElement<Object?> _element;
  bool _initialized = false;
  late T _start = widget.from ?? widget.value;
  late T _end = widget.value;

  // The node's writes when the last change began: until the engine writes again, its `t` is
  // still the last change's, and the new one shows from its start.
  int? _changedAt;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _engine = widget.engine ?? GerakStageScope.of(context).engine;
    _element = own(_engine, const {'t': 1}, name: widget.name);
    _initialized = true;
    if (widget.from != null) _go();
  }

  @override
  void didUpdateWidget(EasedValue<T> old) {
    super.didUpdateWidget(old);
    if (!_initialized) return;
    if (old.value == widget.value) return;
    // From what shows now, so a change midway carries on from there.
    _start = _shown;
    _end = widget.value;
    _go();
  }

  T get _shown {
    final node = _element.gerakNode;
    if (_changedAt == node.writes) return _start;
    final t = node.pose['t'] ?? 1;
    if (t >= 1) return _end;
    if (t <= 0) return _start;
    return widget.lerp(_start, _end, t);
  }

  bool get _reduced => widget.reduced ?? _engine.policy.isReduced;

  void _go() {
    if (_reduced) {
      // Shows the new value at once, whatever `t` still reads.
      _start = _end;
      _changedAt = null;
      _element.set(const {'t': 1});
      return;
    }
    _changedAt = _element.gerakNode.writes;
    _element.run(_blend, (
      ms: widget.ms,
      ease: widget.ease ?? Eases.cubicInOut,
    ));
  }

  @override
  Widget build(BuildContext context) => Moved(
    node: _element.gerakNode,
    selfFade: true,
    child: widget.child,
    builder: (context, _, child) => widget.builder(context, _shown, child),
  );
}
