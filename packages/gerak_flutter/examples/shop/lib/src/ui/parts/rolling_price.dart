import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart';
import 'package:provider/provider.dart';

import '../../motion/shop_stage.dart';

/// How long one character takes to roll, and how much later each next one starts, in ms.
const rollMs = 320.0;
const rollStaggerMs = 45.0;

/// A price whose characters roll like an odometer's when it changes: each one that changes slides
/// up and out as the new one slides up in, from the right-hand end first. A sign in front, like
/// the dollar, stays put, and a digit the price grows rolls in from below.
class RollingPrice extends StatefulWidget {
  final String text;
  final TextStyle style;

  const RollingPrice(this.text, {super.key, required this.style});

  @override
  State<RollingPrice> createState() => _RollingPriceState();
}

class _RollingPriceState extends State<RollingPrice> {
  // How many characters followed the sign when last built, so a new one knows it is new.
  int? _shown;

  @override
  Widget build(BuildContext context) {
    final chars = widget.text.characters.toList();
    var lead = 0;
    while (lead < chars.length && !_isDigit(chars[lead])) {
      lead += 1;
    }
    final before = _shown;
    _shown = chars.length - lead;
    final last = chars.length - 1;
    return Semantics(
      label: widget.text,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, char) in chars.indexed)
            if (i < lead)
              _RollingChar(
                // A new one when the price grows a digit, so the sign is drawn at its new place
                // rather than sliding there in one frame.
                key: ValueKey<String>('lead $i of ${chars.length}'),
                char: char,
                style: widget.style,
                delay: 0,
              )
            else
              _RollingChar(
                // Counted from the right, so the cents stay the cents when the price grows a digit.
                key: ValueKey<int>(last - i),
                char: char,
                style: widget.style,
                delay: (last - i) * rollStaggerMs,
                enter: before != null && last - i >= before,
              ),
        ],
      ),
    );
  }
}

bool _isDigit(String char) => '0123456789'.contains(char);

class _RollingChar extends StatefulWidget {
  final String char;
  final TextStyle style;
  final double delay;

  /// Whether it is a digit the price just grew, to roll in from below as the others turn.
  final bool enter;

  const _RollingChar({
    super.key,
    required this.char,
    required this.style,
    required this.delay,
    this.enter = false,
  });

  @override
  State<_RollingChar> createState() => _RollingCharState();
}

class _RollingCharState extends State<_RollingChar>
    with GerakOwner<_RollingChar> {
  late final ShopStage _stage;
  late final GerakElement<Object> _outElement;
  late final GerakElement<Object> _inElement;
  String? _old;

  @override
  void initState() {
    super.initState();
    _stage = context.read<ShopStage>();
    _outElement = own(_stage.engine, const {'opacity': 0}, name: 'roll out');
    final enter = widget.enter && !_stage.reduced;
    _inElement = own(
      _stage.engine,
      enter ? const {'opacity': 0} : const {},
      name: 'roll in',
    );
    if (enter) {
      // Started while the frame builds, so drawn at once: the new digit never shows at rest.
      _inElement.run(_rollIn, _params);
    }
  }

  _Roll get _params =>
      (height: (widget.style.fontSize ?? 14) * 1.2, delay: widget.delay);

  @override
  void didUpdateWidget(_RollingChar old) {
    super.didUpdateWidget(old);
    if (old.char == widget.char || _stage.reduced) return;
    _old = old.char;
    _outElement
      ..cut()
      ..run(_rollOut, _params);
    _inElement
      ..cut()
      ..run(_rollIn, _params);
    // Started while the frame builds, so both rolls are drawn in this frame: the new character
    // never shows at rest before the old one goes.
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
            node: _inElement.gerakNode,
            child: Text(widget.char, style: widget.style),
          ),
          if (old != null)
            Positioned.fill(
              child: Moved(
                node: _outElement.gerakNode,
                child: Center(child: Text(old, style: widget.style)),
              ),
            ),
        ],
      ),
    );
  }
}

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
