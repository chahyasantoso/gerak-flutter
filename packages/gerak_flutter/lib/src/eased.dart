import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' hide Element;
import 'package:gerak/moves.dart';

import 'owner.dart';
import 'stage.dart';
import 'widget.dart';

/// A fade, slide or scale to a value, as `AnimatedOpacity`, `AnimatedSlide` and `AnimatedScale`
/// do, but run by gerak on [engine], so it is drawn in the same frame as every other move and the
/// scene check follows it.
///
/// Flutter's own implicit animations change an opacity or transform beside the pose, so inside a
/// `Moved` the scene check reports them as "drawn differs". Use this in their place: give it the
/// value to end at, and when that value changes it eases there over [ms] from wherever it is,
/// even midway. The first build shows the value at once, unless [from] says where to start.
///
/// ```dart
/// Eased(
///   engine: stage.engine,
///   opacity: open ? 1 : 0,
///   offset: open ? Offset.zero : const Offset(0, 24),
///   child: const Text('Saved'),
/// )
/// ```
class Eased extends StatefulWidget {
  /// The engine that runs it. When omitted, reads from the nearest [GerakStageScope].
  final Engine<Object?>? engine;

  /// The opacity to end at, from 0 to 1.
  final double opacity;

  /// Where to end, in logical px from where the child is laid out.
  final Offset offset;

  /// The scale to end at, about [alignment].
  final double scale;

  /// Where the first build starts, as a pose of `opacity`, `x`, `y` and `scale`, to ease in from
  /// there; null starts at the values given.
  final Pose? from;

  /// How long each change takes, in ms.
  final double ms;

  /// The curve; default `Eases.cubicInOut`.
  final Ease? ease;

  /// Jumps to each new value instead of easing there, as for reduced motion. When null, follows
  /// [engine]'s [MotionPolicy]; an explicit `true` or `false` overrides it.
  final bool? reduced;

  /// The point the scale is about.
  final AlignmentGeometry alignment;

  /// The node's name, for the scene check's findings.
  final String name;

  /// The widget that eases between poses.
  final Widget child;

  /// Creates a widget that eases [child] to [opacity], [offset], and [scale] on [engine].
  const Eased({
    super.key,
    this.engine,
    this.opacity = 1,
    this.offset = Offset.zero,
    this.scale = 1,
    this.from,
    this.ms = 250,
    this.ease,
    this.reduced,
    this.alignment = Alignment.center,
    this.name = 'eased',
    required this.child,
  });

  @override
  State<Eased> createState() => _EasedState();
}

class _EasedState extends State<Eased> with GerakOwner<Eased> {
  late final Engine<Object?> _engine;
  late final GerakElement<Object?> _element;
  bool _initialized = false;

  static Pose _target(Eased w) => {
    'opacity': w.opacity,
    'x': w.offset.dx,
    'y': w.offset.dy,
    'scale': w.scale,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _engine = widget.engine ?? GerakStageScope.of(context).engine;
    _element = own(_engine, widget.from ?? _target(widget), name: widget.name);
    _initialized = true;
    if (widget.from != null) _go();
  }

  @override
  void didUpdateWidget(Eased old) {
    super.didUpdateWidget(old);
    if (!_initialized) return;
    if (old.opacity != widget.opacity ||
        old.offset != widget.offset ||
        old.scale != widget.scale) {
      _go();
    }
  }

  bool get _reduced => widget.reduced ?? _engine.policy.isReduced;

  void _go() {
    final reduced = _reduced;
    if (reduced) _element.cut();
    _element.run(
      easeTo,
      EaseToParams(
        to: _target(widget),
        ms: reduced ? 1 : widget.ms,
        ease: widget.ease,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Moved(
    node: _element.gerakNode,
    alignment: widget.alignment,
    child: widget.child,
  );
}
