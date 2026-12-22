import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' hide Element;
import 'package:gerak/moves.dart';

import 'owner.dart';
import 'stage.dart';
import 'widget.dart';

/// Swaps one child for the next, as `AnimatedSwitcher` does, but run by gerak on [engine], in the
/// same frame as every other move. When [child] is a different widget (another type or key, as
/// [Widget.canUpdate] says), the old one eases to [out] and is taken out of the tree, and the new
/// one eases in from [enter], both at once and over [ms]. The first child shows at once.
///
/// Give each child a key when only its contents change: `Icon(Icons.play_arrow, key:
/// ValueKey('play'))`.
///
/// ```dart
/// GerakSwitcher(
///   engine: stage.engine,
///   child: playing
///       ? const Icon(Icons.pause, key: ValueKey('pause'))
///       : const Icon(Icons.play_arrow, key: ValueKey('play')),
/// )
/// ```
class GerakSwitcher extends StatefulWidget {
  /// The engine that runs it. When omitted, reads from the nearest [GerakStageScope].
  final Engine<Object?>? engine;

  /// The child shown.
  final Widget child;

  /// Where a new child comes in from: faded and a little small, by default.
  final Pose enter;

  /// Where an old child goes: faded and a little small, by default.
  final Pose out;

  /// How long a swap takes, in ms.
  final double ms;

  /// The curve; default `Eases.cubicInOut`.
  final Ease? ease;

  /// Only fades, as for reduced motion. When null, follows [engine]'s [MotionPolicy]; an explicit
  /// `true` or `false` overrides it.
  final bool? reduced;

  /// How the children sit over each other while they swap.
  final AlignmentGeometry alignment;

  /// The children's nodes' name, for the scene check's findings.
  final String name;

  /// Creates a switcher that animates between old and new [child] widgets on [engine].
  const GerakSwitcher({
    super.key,
    this.engine,
    required this.child,
    this.enter = const {'opacity': 0, 'scale': 0.8},
    this.out = const {'opacity': 0, 'scale': 0.8},
    this.ms = 200,
    this.ease,
    this.reduced,
    this.alignment = Alignment.center,
    this.name = 'switched',
  });

  @override
  State<GerakSwitcher> createState() => _GerakSwitcherState();
}

typedef _Shown = ({Widget child, GerakElement<Object?> element, Key key});

class _GerakSwitcherState extends State<GerakSwitcher> {
  late final Engine<Object?> _engine;
  _Shown? _shown;
  final List<_Shown> _leaving = [];
  var _made = 0;
  bool _closing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shown != null) return;
    _engine = widget.engine ?? GerakStageScope.of(context).engine;
    _shown = _come(widget.child, enter: false);
  }

  static const _rest = <String, double>{'opacity': 1, 'scale': 1};

  bool get _reduced => widget.reduced ?? _engine.policy.isReduced;

  Pose _calm(Pose pose) => _reduced ? {'opacity': pose['opacity'] ?? 1} : pose;

  _Shown _come(Widget child, {required bool enter}) {
    late final _Shown shown;
    final node = GerakNode(
      name: widget.name,
      onRemoved: (node) {
        node.dispose();
        if (_closing || !mounted) return;
        setState(() => _leaving.remove(shown));
      },
    );
    final element = _engine.element(
      node,
      enter ? {..._rest, ..._calm(widget.enter)} : _rest,
    );
    if (enter) {
      element.run(
        easeTo,
        EaseToParams(to: _rest, ms: widget.ms, ease: widget.ease),
      );
    }
    shown = (child: child, element: element, key: ValueKey<int>(_made++));
    return shown;
  }

  @override
  void didUpdateWidget(GerakSwitcher old) {
    super.didUpdateWidget(old);
    final current = _shown;
    if (current == null) return;
    if (Widget.canUpdate(current.child, widget.child)) {
      _shown = (
        child: widget.child,
        element: current.element,
        key: current.key,
      );
      return;
    }
    current.element.removeWith(
      easeTo,
      EaseToParams(
        to: {..._rest, ..._calm(widget.out)},
        ms: widget.ms,
        ease: widget.ease,
      ),
    );
    _leaving.add(current);
    _shown = _come(widget.child, enter: true);
  }

  @override
  void dispose() {
    _closing = true;
    for (final shown in [..._leaving, ?_shown]) {
      shown.element.remove(now: true);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = _shown!;
    return Stack(
      alignment: widget.alignment,
      children: [
        for (final shown in [..._leaving, current])
          KeyedSubtree(
            key: shown.key,
            child: ExcludeSemantics(
              excluding: shown.key != current.key,
              child: IgnorePointer(
                ignoring: shown.key != current.key,
                child: Moved(node: shown.element.gerakNode, child: shown.child),
              ),
            ),
          ),
      ],
    );
  }
}
