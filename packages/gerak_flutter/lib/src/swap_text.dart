import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' hide Element;
import 'package:gerak/moves.dart' show LetterMoves, riseLetters;

import 'stage.dart';
import 'text.dart';
import 'widget.dart';

/// A title that changes letter by letter: when [text] (or [style]) changes, the old letters go
/// with [moves]' `letterOut` and the new ones come with its `letterIn`, once the old ones are
/// most of the way out. By default ([riseLetters]) the old letters lift and fade, and the new
/// ones rise in one after another, tipping up as they come. The first text comes in the same way;
/// pass [enter] false to show it at once.
///
/// Each text is laid out whole by [SplitText], so kerning stays that of the full text, and a
/// leaving text keeps the style it came in with, so it never reflows. With [fit], a text too wide
/// for the room is scaled down to fit it, on one line.
///
/// ```dart
/// SwapText(workout.name, engine: stage.engine, style: titleStyle, reduced: stage.reduced)
/// ```
class SwapText extends StatefulWidget {
  /// The text shown.
  final String text;

  /// The engine the letters move on. When omitted, reads from the nearest [GerakStageScope].
  final Engine<Object?>? engine;

  /// The text style, as in [Text].
  final TextStyle? style;

  /// Whether motion is reduced: the moves only fade. When null, follows [engine]'s [MotionPolicy];
  /// an explicit `true` or `false` overrides it.
  final bool? reduced;

  /// How the letters come and go.
  final LetterMoves moves;

  /// Whether the first text comes in, or shows at once.
  final bool enter;

  /// How the text is aligned in its room.
  final TextAlign textAlign;

  /// Whether a text too wide for the room scales down to fit it, on one line.
  final bool fit;

  /// What each letter's node is called, with its place after it: `<name> 0`, `<name> 1`, and on.
  final String name;

  /// Creates a title widget that animates letter-by-letter swaps of [text] on [engine].
  SwapText(
    this.text, {
    super.key,
    this.engine,
    this.style,
    this.reduced,
    LetterMoves? moves,
    this.enter = true,
    this.textAlign = TextAlign.center,
    this.fit = true,
    this.name = 'letter',
  }) : moves = moves ?? riseLetters;

  @override
  State<SwapText> createState() => _SwapTextState();
}

typedef _Shown = ({
  TextSplit split,
  TextStyle? style,
  List<GerakElement<Object?>> elements,
});

class _SwapTextState extends State<SwapText> {
  late final Engine<Object?> _engine;
  bool _ready = false;
  _Shown? _shown;
  final List<_Shown> _leaving = [];
  final List<GerakElement<Object?>> _stands = [];
  bool _closing = false;

  bool get _reduced => widget.reduced ?? _engine.policy.isReduced;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    _engine = widget.engine ?? GerakStageScope.of(context).engine;
    if (widget.enter) {
      _shown = _come(widget.text, at: 0, style: widget.style);
    }
  }

  /// Lays out [text] and starts its letters coming in [at] ms from now, or shows them at once
  /// when [at] is null.
  _Shown _come(String text, {required double? at, required TextStyle? style}) {
    // Each letter's node goes once the engine takes its element out, after its exit.
    final split = splitText(text, name: widget.name, onRemoved: _dispose);
    final calm = _reduced;
    final moves = widget.moves;
    final elements = [
      for (final (i, piece) in split.pieces.indexed)
        if (at == null)
          _engine.element(piece.node, const {'opacity': 1})
        else
          _engine.element(piece.node, moves.from(calm: calm))
            ..run(moves.letterIn, (place: i, calm: calm, delay: at)),
    ];
    return (split: split, style: style, elements: elements);
  }

  @override
  void didUpdateWidget(SwapText old) {
    super.didUpdateWidget(old);
    if (!_ready) return;
    if (old.text == widget.text && old.style == widget.style) return;
    final leaving = _shown ?? _come(old.text, at: null, style: old.style);
    final calm = _reduced;
    final moves = widget.moves;
    for (final (i, element) in leaving.elements.indexed) {
      element.removeWith(moves.letterOut, (place: i, calm: calm, delay: 0.0));
    }
    // A stand-in leaves with the last letter; once it is gone the old text is taken out of the
    // tree, so its letters never show again at rest.
    late final GerakElement<Object?> stand;
    final out = GerakNode(
      name: '${widget.name} out',
      onRemoved: (node) {
        node.dispose();
        _stands.remove(stand);
        if (_closing || !mounted) return;
        setState(() => _leaving.remove(leaving));
      },
    );
    stand = _engine.element(out, const {'opacity': 1})
      ..removeWith(moves.letterOut, (
        place: leaving.elements.length - 1,
        calm: calm,
        delay: 0.0,
      ));
    _stands.add(stand);
    _leaving.add(leaving);
    _shown = _come(
      widget.text,
      at: moves.outMs(leaving.elements.length, calm: calm),
      style: widget.style,
    );
  }

  @override
  void dispose() {
    _closing = true;
    for (final stand in [..._stands]) {
      stand.remove(now: true);
    }
    for (final shown in [..._leaving, ?_shown]) {
      for (final element in shown.elements) {
        element.remove(now: true);
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_shown == null && _leaving.isEmpty) {
      return Stack(
        alignment: _alignment(widget.textAlign),
        children: [
          _fitted(
            Text(
              widget.text,
              style: widget.style,
              textAlign: widget.textAlign,
              maxLines: widget.fit ? 1 : null,
              softWrap: !widget.fit,
            ),
          ),
        ],
      );
    }
    return Stack(
      alignment: _alignment(widget.textAlign),
      children: [
        for (final shown in [..._leaving, ?_shown])
          _fitted(
            key: ObjectKey(shown.split),
            SplitText(
              shown.split,
              style: shown.style,
              textAlign: widget.textAlign,
              maxLines: widget.fit ? 1 : null,
            ),
          ),
      ],
    );
  }

  Widget _fitted(Widget text, {Key? key}) => widget.fit
      ? FittedBox(
          key: key,
          fit: BoxFit.scaleDown,
          alignment: _alignment(widget.textAlign),
          child: text,
        )
      : KeyedSubtree(key: key, child: text);
}

void _dispose(GerakNode node) => node.dispose();

/// Where the old and new texts sit against each other, so a left-aligned title swaps on its left
/// edge rather than round its middle.
AlignmentDirectional _alignment(TextAlign align) => switch (align) {
  TextAlign.left || TextAlign.start => AlignmentDirectional.centerStart,
  TextAlign.right || TextAlign.end => AlignmentDirectional.centerEnd,
  _ => AlignmentDirectional.center,
};
