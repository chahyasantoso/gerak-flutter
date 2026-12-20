import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' hide Element;

import 'owner.dart';
import 'widget.dart';

/// A number or price whose characters roll like an odometer's when it changes, run by gerak on
/// [engine]: each character that changes slides up and out as the new one slides up in, from the
/// right-hand end first, [staggerMs] apart. A sign in front, like a dollar, stays put, and a digit
/// the number grows rolls in from below.
///
/// Each digit keeps the room of the widest digit in [style], so the number does not shuffle
/// sideways as a 1 turns into an 8; set [steadyWidth] false to give each digit its own width.
///
/// ```dart
/// RollingCount('\$${total.toStringAsFixed(2)}', engine: stage.engine, style: priceStyle)
/// ```
class RollingCount extends StatefulWidget {
  /// What it shows; digits roll, and everything before the first digit stays put.
  final String text;

  /// The engine that runs the rolls.
  final Engine<Object?> engine;

  /// The text style, merged over the ambient `DefaultTextStyle`.
  final TextStyle? style;

  /// How long one character takes to roll, in ms.
  final double rollMs;

  /// How much later each next character, from the right, starts its roll, in ms.
  final double staggerMs;

  /// Swaps characters at once instead of rolling, as for reduced motion.
  final bool reduced;

  /// Whether each digit keeps the room of the widest digit.
  final bool steadyWidth;

  /// A name for its digits' nodes, such as `'track 3 reps'`, so a scene check's finding reads
  /// `track 3 reps roll in#2` rather than only `roll in#2`.
  final String name;

  const RollingCount(
    this.text, {
    super.key,
    required this.engine,
    this.style,
    this.rollMs = 320,
    this.staggerMs = 45,
    this.reduced = false,
    this.steadyWidth = true,
    this.name = '',
  });

  @override
  State<RollingCount> createState() => _RollingCountState();
}

class _RollingCountState extends State<RollingCount> {
  // How many characters followed the sign when last built, so a new one knows it is new.
  int? _shown;

  // The widest digit's width for each style and text scale measured, shared by every count: a
  // page that opens with a price would otherwise lay out ten digits again each time.
  static final Map<(TextStyle, TextScaler), double> _digitWidths = {};

  double? _widestDigit(TextStyle style, TextScaler scaler) {
    if (!widget.steadyWidth) return null;
    final known = _digitWidths[(style, scaler)];
    if (known != null) return known;
    var widest = 0.0;
    for (final digit in '0123456789'.split('')) {
      final painter = TextPainter(
        text: TextSpan(text: digit, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    if (_digitWidths.length >= 32) _digitWidths.clear();
    _digitWidths[(style, scaler)] = widest;
    return widest;
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    final digitWidth = _widestDigit(style, MediaQuery.textScalerOf(context));
    final chars = widget.text.characters.toList();
    var lead = 0;
    while (lead < chars.length && !_isDigit(chars[lead])) {
      lead += 1;
    }
    final before = _shown;
    _shown = chars.length - lead;
    final last = chars.length - 1;
    final roll = (
      height: (style.fontSize ?? 14) * (style.height ?? 1.2),
      ms: widget.rollMs,
    );
    Widget sized(String char, Widget child) =>
        digitWidth != null && _isDigit(char)
        ? SizedBox(width: digitWidth, child: child)
        : child;
    return Semantics(
      label: widget.text,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, char) in chars.indexed)
            sized(
              char,
              _RollingChar(
                // A lead character is new when the number grows a digit, so the sign is drawn
                // at its new place rather than sliding there in one frame. The rest are
                // counted from the right, so the cents stay the cents when the number grows.
                key: i < lead
                    ? ValueKey<String>('lead $i of ${chars.length}')
                    : ValueKey<int>(last - i),
                char: char,
                style: style,
                engine: widget.engine,
                name: widget.name,
                reduced: widget.reduced,
                roll: (
                  height: roll.height,
                  ms: roll.ms,
                  delay: i < lead ? 0 : (last - i) * widget.staggerMs,
                ),
                enter: i >= lead && before != null && last - i >= before,
              ),
            ),
        ],
      ),
    );
  }
}

bool _isDigit(String char) => '0123456789'.contains(char);

typedef _Roll = ({double height, double ms, double delay});

class _RollingChar extends StatefulWidget {
  final String char;
  final TextStyle style;
  final Engine<Object?> engine;
  final String name;
  final bool reduced;
  final _Roll roll;

  /// Whether it is a digit the number just grew, to roll in from below as the others turn.
  final bool enter;

  const _RollingChar({
    super.key,
    required this.char,
    required this.style,
    required this.engine,
    required this.name,
    required this.reduced,
    required this.roll,
    this.enter = false,
  });

  @override
  State<_RollingChar> createState() => _RollingCharState();
}

class _RollingCharState extends State<_RollingChar>
    with GerakOwner<_RollingChar> {
  late final GerakElement<Object?> _outElement;
  late final GerakElement<Object?> _inElement;
  String? _old;

  @override
  void initState() {
    super.initState();
    final prefix = widget.name.isEmpty ? '' : '${widget.name} ';
    _outElement = own(widget.engine, const {
      'opacity': 0,
    }, name: '${prefix}roll out');
    final enter = widget.enter && !widget.reduced;
    _inElement = own(
      widget.engine,
      enter ? const {'opacity': 0} : const {},
      name: '${prefix}roll in',
    );
    // Started while the frame builds, so drawn at once: the new digit never shows at rest.
    if (enter) _inElement.run(_rollIn, widget.roll);
  }

  @override
  void didUpdateWidget(_RollingChar old) {
    super.didUpdateWidget(old);
    if (old.char == widget.char || widget.reduced) return;
    _old = old.char;
    // Both rolls start while the frame builds, so they are drawn in this frame: the new
    // character never shows at rest before the old one goes.
    _outElement
      ..cut()
      ..run(_rollOut, widget.roll);
    _inElement
      ..cut()
      ..run(_rollIn, widget.roll);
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

double _rolled(double t, _Roll roll) {
  final u = ((t - roll.delay) / roll.ms).clamp(0.0, 1.0);
  return 1 - math.pow(1 - u, 3).toDouble();
}

/// The old character: in place until its turn, then up and out.
final _rollOut = Move<_Roll>((t, _, roll, _) {
  if (t >= roll.delay + roll.ms + 1) return null;
  final e = _rolled(t, roll);
  return {'y': -roll.height * e, 'opacity': 1 - e};
}, name: 'roll out');

/// The new character: below, unseen, until its turn, then up into place. It shows from its
/// second frame on, so the frame it takes the place of the old one, below, shows nothing.
final _rollIn = Move<_Roll>((t, _, roll, _) {
  if (t >= roll.delay + roll.ms + 1) return null;
  final e = _rolled(t, roll);
  return {
    'y': roll.height * (1 - e),
    'opacity': ((e - 0.15) / 0.85).clamp(0.0, 1.0),
  };
}, name: 'roll in');
