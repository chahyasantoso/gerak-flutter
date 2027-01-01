import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' hide Element;

import 'owner.dart';
import 'stage.dart';
import 'widget.dart';

/// A number or price whose characters roll like an odometer's when it changes, run by gerak on
/// [engine]: each character that changes slides up and out as the new one slides up in, from the
/// right-hand end first, [staggerMs] apart. A sign in front, like a dollar, stays put, and a digit
/// the number grows rolls in from below.
///
/// Each digit keeps the room of the widest digit in [style], so the number does not shuffle
/// sideways as a 1 turns into an 8; set [steadyWidth] false to give each digit its own width.
/// [minDigits] keeps room for that many digits, the number at the end of it, so going from 9 to
/// 10 moves nothing beside it; with [pad] that room is filled with leading zeros instead, as a
/// clock's seconds (`7` shows as `07`). A new [style], as on a theme switch, draws the number
/// afresh rather than rolling it.
///
/// ```dart
/// RollingCount('\$${total.toStringAsFixed(2)}', engine: stage.engine, style: priceStyle)
/// ```
class RollingCount extends StatefulWidget {
  /// What it shows; digits roll, and everything before the first digit stays put.
  final String text;

  /// The engine that runs the rolls. When omitted, reads from the nearest [GerakStageScope].
  final Engine<Object?>? engine;

  /// The text style, merged over the ambient `DefaultTextStyle`.
  final TextStyle? style;

  /// How long one character takes to roll, in ms.
  final double rollMs;

  /// How much later each next character, from the right, starts its roll, in ms.
  final double staggerMs;

  /// Swaps characters at once instead of rolling, as for reduced motion. When null, follows
  /// [engine]'s [MotionPolicy]; an explicit `true` or `false` overrides it.
  final bool? reduced;

  /// Whether each digit keeps the room of the widest digit.
  final bool steadyWidth;

  /// How many digits it keeps room for, at least: the number sits at the end of that room.
  final int minDigits;

  /// Whether to fill [minDigits] with leading zeros rather than leave the room blank.
  final bool pad;

  /// A name for its digits' nodes, such as `'track 3 reps'`, so a scene check's finding reads
  /// `track 3 reps roll in#2` rather than only `roll in#2`.
  final String name;

  /// Creates an odometer-style rolling text display for [text] driven by [engine].
  const RollingCount(
    this.text, {
    super.key,
    this.engine,
    this.style,
    this.rollMs = 320,
    this.staggerMs = 45,
    this.reduced,
    this.steadyWidth = true,
    this.name = '',
    this.minDigits = 0,
    this.pad = false,
  }) : assert(minDigits >= 0);

  @override
  State<RollingCount> createState() => _RollingCountState();
}

class _RollingCountState extends State<RollingCount> {
  // How many characters followed the sign when last built, so a new one knows it is new.
  int? _shown;

  // The style last built with: a new one draws the number afresh.
  TextStyle? _style;

  // The widest digit's width for each style and text scale measured, shared by every count: a
  // page that opens with a price would otherwise lay out ten digits again each time.
  static final Map<(TextStyle, TextScaler), double> _digitWidths = {};

  double _widestDigit(TextStyle style, TextScaler scaler) {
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
    final engine = widget.engine ?? GerakStageScope.of(context).engine;
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    final widest = _widestDigit(style, MediaQuery.textScalerOf(context));
    final digitWidth = widget.steadyWidth ? widest : null;
    final chars = widget.text.characters.toList();
    var lead = 0;
    while (lead < chars.length && !_isDigit(chars[lead])) {
      lead += 1;
    }
    var missing = widget.minDigits - chars.where(_isDigit).length;
    if (widget.pad && missing > 0) {
      chars.insertAll(lead, List.filled(missing, '0'));
      missing = 0;
    }
    final restyled = _style != null && _style != style;
    _style = style;
    final before = restyled ? null : _shown;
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
      // Keyed by style, so a new style builds every character afresh, at rest.
      child: Row(
        key: ValueKey<TextStyle>(style),
        mainAxisSize: MainAxisSize.min,
        children: [
          if (missing > 0) SizedBox(width: missing * widest),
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
                engine: engine,
                name: widget.name,
                reduced: widget.reduced ?? engine.policy.isReduced,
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
  GerakElement<Object?>? _outElement;
  late final GerakElement<Object?> _inElement;
  String? _old;
  bool _everRolled = false;

  String get _prefix => widget.name.isEmpty ? '' : '${widget.name} ';

  @override
  void initState() {
    super.initState();
    final enter = widget.enter && !widget.reduced;
    _inElement = own(
      widget.engine,
      enter ? const {'opacity': 0} : const {},
      name: '${_prefix}roll in',
    );
    // Started while the frame builds, so drawn at once: the new digit never shows at rest.
    if (enter) {
      _everRolled = true;
      _inElement.run(_rollIn, widget.roll);
    }
  }

  @override
  void didUpdateWidget(_RollingChar old) {
    super.didUpdateWidget(old);
    if (widget.reduced && !old.reduced && _everRolled) {
      _inElement
        ..stop()
        ..set(const {'y': 0, 'opacity': 1});
      _outElement
        ?..stop()
        ..set({'y': -widget.roll.height, 'opacity': 0});
    }
    if (old.char == widget.char || widget.reduced) return;
    _old = old.char;
    _everRolled = true;
    // Both rolls start while the frame builds, so they are drawn in this frame: the new
    // character never shows at rest before the old one goes.
    final out = _outElement ??= own(widget.engine, const {
      'opacity': 0,
    }, name: '${_prefix}roll out');
    out
      ..cut()
      ..run(_rollOut, widget.roll);
    _inElement
      ..cut()
      ..run(_rollIn, widget.roll);
  }

  // The last subtree built, and what it was built from: a parent that rebuilds with the same
  // character and style gets the same widget back, so Flutter skips the subtree.
  Widget? _built;
  (String, String?, TextStyle)? _builtFrom;

  @override
  Widget build(BuildContext context) {
    final old = _old;
    final from = (widget.char, old, widget.style);
    if (_built case final built? when _builtFrom == from) return built;
    _builtFrom = from;
    return _built = ClipRect(
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Moved(
            node: _inElement.gerakNode,
            child: Text(widget.char, style: widget.style),
          ),
          if (old != null && _outElement != null)
            Positioned.fill(
              child: Moved(
                node: _outElement!.gerakNode,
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
