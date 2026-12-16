import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../../motion/shop_stage.dart';

/// How long one character takes to roll, and how much later each next one starts, in ms.
const rollMs = 320.0;
const rollStaggerMs = 45.0;

/// A price whose characters roll like an odometer's when it changes: each one that changes slides
/// up and out as the new one slides up in, from the right-hand end first.
class RollingPrice extends StatelessWidget {
  final String text;
  final TextStyle style;

  const RollingPrice(this.text, {super.key, required this.style});

  @override
  Widget build(BuildContext context) {
    final chars = text.characters.toList();
    final last = chars.length - 1;
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, char) in chars.indexed)
            _RollingChar(
              // Counted from the right, so the cents stay the cents when the price grows a digit.
              key: ValueKey<int>(last - i),
              char: char,
              style: style,
              delay: (last - i) * rollStaggerMs,
            ),
        ],
      ),
    );
  }
}

class _RollingChar extends StatefulWidget {
  final String char;
  final TextStyle style;
  final double delay;

  const _RollingChar({
    super.key,
    required this.char,
    required this.style,
    required this.delay,
  });

  @override
  State<_RollingChar> createState() => _RollingCharState();
}

class _RollingCharState extends State<_RollingChar> {
  // Each goes once the engine has let go of it.
  final GerakNode _out = GerakNode(name: 'roll out', onRemoved: _dispose);
  final GerakNode _in = GerakNode(name: 'roll in', onRemoved: _dispose);
  late final ShopStage _stage;
  late final GerakElement<Object> _outElement;
  late final GerakElement<Object> _inElement;
  String? _old;

  @override
  void initState() {
    super.initState();
    _stage = context.read<ShopStage>();
    _outElement = _stage.engine.element(_out, const {'opacity': 0});
    _inElement = _stage.engine.element(_in, const {});
  }

  @override
  void didUpdateWidget(_RollingChar old) {
    super.didUpdateWidget(old);
    if (old.char == widget.char || _stage.reduced) return;
    _old = old.char;
    final height = (widget.style.fontSize ?? 14) * 1.2;
    final params = (height: height, delay: widget.delay);
    _outElement
      ..cut()
      ..run(_rollOut, params);
    _inElement
      ..cut()
      ..run(_rollIn, params);
  }

  @override
  void dispose() {
    _outElement.remove();
    _inElement.remove();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final old = _old;
    return ClipRect(
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Moved(
            node: _in,
            child: Text(widget.char, style: widget.style),
          ),
          if (old != null)
            Positioned.fill(
              child: Moved(
                node: _out,
                child: Center(child: Text(old, style: widget.style)),
              ),
            ),
        ],
      ),
    );
  }
}

void _dispose(GerakNode node) => node.dispose();

typedef _Roll = ({double height, double delay});

double _rolled(double t, _Roll roll) {
  final u = ((t - roll.delay) / rollMs).clamp(0.0, 1.0);
  return 1 - math.pow(1 - u, 3).toDouble();
}

/// The old character: in place until its turn, then up and out.
final _rollOut = Move<_Roll>((t, _, roll, _) {
  if (t >= roll.delay + rollMs + 1) return null;
  final e = _rolled(t, roll);
  return {'y': -roll.height * e, 'opacity': 1 - e};
}, name: 'roll out');

/// The new character: below, unseen, until its turn, then up into place. It shows from its
/// second frame on, so the frame it takes the place of the old one, below, shows nothing.
final _rollIn = Move<_Roll>((t, _, roll, _) {
  if (t >= roll.delay + rollMs + 1) return null;
  final e = _rolled(t, roll);
  return {
    'y': roll.height * (1 - e),
    'opacity': ((e - 0.15) / 0.85).clamp(0.0, 1.0),
  };
}, name: 'roll in');
