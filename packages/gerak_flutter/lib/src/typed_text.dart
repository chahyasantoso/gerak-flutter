import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak/gerak.dart' hide Element;
import 'package:gerak/moves.dart' show LetterMoves, dropLetters;

import 'stage.dart';
import 'widget.dart';

/// Text as it is typed, each letter moved on its own: by default ([dropLetters]) a new letter
/// drops in from above and lands with a bounce, and a deleted one tips over and falls away from
/// where it stood. An unseen [EditableText] over it takes the typing, so the keyboard, cursor
/// keys, selection and pasting all work as usual; the letters show what it holds, with a caret of
/// their own at the field's cursor. An edit in the middle moves only the letters it changes.
///
/// It needs no Material: it works under a `MaterialApp` or a plain `WidgetsApp`. Text too long
/// for the room shrinks to fit it ([fit]).
///
/// ```dart
/// TypedText(
///   text: name,
///   onChanged: (value) => setState(() => name = value),
///   engine: stage.engine,
///   style: nameStyle,
///   caret: accent,
///   hint: 'Name',
/// )
/// ```
class TypedText extends StatefulWidget {
  /// The text shown; set it from [onChanged] to keep the two the same.
  final String text;

  /// Called with the field's text each time the typing changes it.
  final ValueChanged<String> onChanged;

  /// The engine the letters move on. When omitted, reads from the nearest [GerakStageScope].
  final Engine<Object?>? engine;

  /// The text style.
  final TextStyle style;

  /// The caret's colour.
  final Color caret;

  /// What shows while the text is empty, and its style.
  final String hint;
  final TextStyle? hintStyle;

  /// Whether motion is reduced: the moves only fade. When null, follows [engine]'s [MotionPolicy];
  /// an explicit `true` or `false` overrides it.
  final bool? reduced;

  /// How the letters come and go.
  final LetterMoves moves;

  /// What each letter's node is called, numbered: `<letterName> 0`, `<letterName> 1`, and on, so a
  /// scene check's findings name them.
  final String letterName;

  /// The unseen field's key, for tests and scripts that type into it.
  final Key? fieldKey;

  /// Whether the field takes the keyboard as soon as it shows.
  final bool autofocus;

  /// The most characters it takes; null for no limit.
  final int? maxLength;
  final TextCapitalization textCapitalization;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;

  /// Whether text too long for the room shrinks to fit; if not, it runs on past the edge.
  final bool fit;

  /// Creates an animated typing field showing [text] on [engine] and reporting edits via [onChanged].
  TypedText({
    super.key,
    required this.text,
    required this.onChanged,
    this.engine,
    required this.style,
    required this.caret,
    this.hint = '',
    this.hintStyle,
    this.reduced,
    LetterMoves? moves,
    this.letterName = 'letter',
    this.fieldKey,
    this.autofocus = false,
    this.maxLength,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction = TextInputAction.done,
    this.onSubmitted,
    this.fit = true,
  }) : moves = moves ?? dropLetters;

  @override
  State<TypedText> createState() => _TypedTextState();
}

/// One letter on show: its character, its node and the element moving it.
typedef _Letter = ({String char, GerakNode node, GerakElement<Object?> moving});

class _TypedTextState extends State<TypedText> {
  late final TextEditingController _field = TextEditingController(
    text: widget.text,
  )..addListener(_moved);
  final FocusNode _focus = FocusNode(debugLabel: 'typed text');
  final List<_Letter> _letters = [];

  /// Letters falling away, each with how far from the start of the text it stood, in px.
  final List<({_Letter letter, double x})> _falling = [];
  var _made = 0;

  /// How many times the text has changed, so the caret steadies at each.
  var _changes = 0;

  /// Where the caret stands, in letters from the start.
  var _caretAt = 0;

  late final Engine<Object?> _engine;
  bool _initialized = false;

  bool get _reduced => widget.reduced ?? _engine.policy.isReduced;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _engine = widget.engine ?? GerakStageScope.of(context).engine;
    // The letters already there when it opens stand still.
    for (final char in widget.text.characters) {
      _letters.add(_letter(char, place: 0, dropping: false));
    }
    _caretAt = _letters.length;
    _initialized = true;
  }

  _Letter _letter(String char, {required int place, required bool dropping}) {
    // The node goes once the engine takes its element out, after any fall.
    final node = GerakNode(
      name: '${widget.letterName} ${_made++}',
      onRemoved: _dispose,
    );
    final calm = _reduced;
    final moving = _engine.element(
      node,
      dropping ? widget.moves.from(calm: calm) : const {'opacity': 1},
    );
    if (dropping) {
      moving.run(widget.moves.letterIn, (place: place, calm: calm, delay: 0.0));
    }
    return (char: char, node: node, moving: moving);
  }

  /// The field's cursor moved: the caret follows it.
  void _moved() {
    final selection = _field.selection;
    final text = _field.text;
    if (!selection.isValid) return;
    final offset = selection.extentOffset.clamp(0, text.length);
    final at = text.substring(0, offset).characters.length;
    if (at != _caretAt && mounted) setState(() => _caretAt = at);
  }

  @override
  void didUpdateWidget(TypedText old) {
    super.didUpdateWidget(old);
    if (!_initialized) return;
    if (widget.text != _field.text) {
      _field.value = TextEditingValue(
        text: widget.text,
        selection: TextSelection.collapsed(offset: widget.text.length),
      );
    }
    _show(widget.text);
  }

  /// Shows [text]: the letters it shares with what is on show at the start and at the end stay,
  /// the old ones between fall away and the new ones drop in.
  void _show(String text) {
    final chars = text.characters.toList();
    final before = [for (final letter in _letters) letter.char];
    var head = 0;
    while (head < chars.length &&
        head < before.length &&
        before[head] == chars[head]) {
      head++;
    }
    var tail = 0;
    while (tail < chars.length - head &&
        tail < before.length - head &&
        before[before.length - 1 - tail] == chars[chars.length - 1 - tail]) {
      tail++;
    }
    if (head == chars.length && head == before.length) return;
    _changes++;
    final starts = _startsOf(before);
    final gone = _letters.sublist(head, before.length - tail);
    for (final (i, letter) in gone.indexed) {
      _fall(letter, starts[head + i], place: i);
    }
    _letters.replaceRange(head, before.length - tail, [
      for (final (i, char) in chars.sublist(head, chars.length - tail).indexed)
        _letter(char, place: i, dropping: true),
    ]);
  }

  /// Where each of [chars] starts in the text they make, laid out whole: kerning, ligatures and
  /// all, in px from its start.
  List<double> _startsOf(List<String> chars) {
    final text = chars.join();
    final painter = TextPainter(
      text: TextSpan(text: text, style: widget.style),
      textDirection: Directionality.maybeOf(context) ?? TextDirection.ltr,
      textScaler: MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
    )..layout();
    final starts = <double>[];
    var at = 0;
    for (final char in chars) {
      final boxes = painter.getBoxesForSelection(
        TextSelection(baseOffset: at, extentOffset: at + char.length),
      );
      starts.add(boxes.isEmpty ? (starts.lastOrNull ?? 0) : boxes.first.left);
      at += char.length;
    }
    painter.dispose();
    return starts;
  }

  /// [letter] falls away from where it stood, [x] px from the start of the text.
  void _fall(_Letter letter, double x, {required int place}) {
    final falling = (letter: letter, x: x);
    _falling.add(falling);
    final cue = (place: place, calm: _reduced, delay: 0.0);
    final stand = GerakNode(
      name: '${letter.node.name} out',
      onRemoved: (node) {
        node.dispose();
        if (!mounted) return;
        setState(() => _falling.remove(falling));
      },
    );
    letter.moving.removeWith(widget.moves.letterOut, cue);
    _engine
        .element(stand, const {'opacity': 1})
        .removeWith(widget.moves.letterOut, cue);
  }

  @override
  void dispose() {
    for (final letter in [..._letters, for (final f in _falling) f.letter]) {
      letter.moving.remove(now: true);
    }
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  Widget _drawn(_Letter letter) => Moved(
    node: letter.node,
    alignment: Alignment.bottomCenter,
    child: Text(letter.char, style: widget.style),
  );

  @override
  Widget build(BuildContext context) {
    final empty = _letters.isEmpty;
    final caret = _focus.hasFocus
        ? _Caret(
            color: widget.caret,
            height: (widget.style.fontSize ?? 30) * 0.9,
            typed: _changes,
          )
        : null;
    final caretAt = _caretAt.clamp(0, _letters.length);
    return Stack(
      alignment: AlignmentDirectional.centerStart,
      children: [
        // The falling letters hang where they stood, taking no room, so the caret and the next
        // letter move up at once; then the letters, with the caret at the field's cursor. Empty,
        // the caret stands before the hint, as in a plain field.
        FittedBox(
          fit: widget.fit ? BoxFit.scaleDown : BoxFit.none,
          alignment: AlignmentDirectional.centerStart,
          clipBehavior: Clip.none,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.shrink(
                child: OverflowBox(
                  alignment: AlignmentDirectional.centerStart,
                  maxWidth: double.infinity,
                  maxHeight: double.infinity,
                  child: Stack(
                    alignment: AlignmentDirectional.centerStart,
                    clipBehavior: Clip.none,
                    children: [
                      for (final f in _falling)
                        Transform.translate(
                          offset: Offset(f.x, 0),
                          child: _drawn(f.letter),
                        ),
                    ],
                  ),
                ),
              ),
              for (final (i, letter) in _letters.indexed) ...[
                if (i == caretAt && caret != null) caret,
                _drawn(letter),
              ],
              if (caretAt == _letters.length && caret != null) caret,
              if (empty)
                Text(widget.hint, style: widget.hintStyle ?? widget.style),
            ],
          ),
        ),
        Positioned.fill(
          child: Opacity(
            opacity: 0,
            child: EditableText(
              key: widget.fieldKey,
              controller: _field,
              focusNode: _focus,
              autofocus: widget.autofocus,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
              inputFormatters: [
                if (widget.maxLength case final max?)
                  LengthLimitingTextInputFormatter(max),
              ],
              textCapitalization: widget.textCapitalization,
              textInputAction: widget.textInputAction,
              style: widget.style,
              cursorColor: widget.caret,
              backgroundCursorColor: widget.caret,
              maxLines: 1,
            ),
          ),
        ),
      ],
    );
  }
}

/// A blinking bar standing in for the unseen field's own cursor. It shows steady the moment a
/// letter comes or goes ([typed] changes), and blinks again after.
class _Caret extends StatefulWidget {
  final Color color;
  final double height;
  final int typed;

  const _Caret({
    required this.color,
    required this.height,
    required this.typed,
  });

  @override
  State<_Caret> createState() => _CaretState();
}

class _CaretState extends State<_Caret> with SingleTickerProviderStateMixin {
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat();

  @override
  void didUpdateWidget(_Caret old) {
    super.didUpdateWidget(old);
    if (old.typed != widget.typed) {
      _blink
        ..value = 0
        ..repeat();
    }
  }

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  @override
  // The blink changes the caret's colour, not its opacity, so the page's motion stays its own.
  // It takes no room, so the letters stay put as it moves between them.
  Widget build(BuildContext context) => SizedBox(
    width: 0,
    height: widget.height,
    child: OverflowBox(
      maxWidth: 3,
      child: AnimatedBuilder(
        animation: _blink,
        builder: (context, _) => ColoredBox(
          color: _blink.value < 0.5 ? widget.color : widget.color.withAlpha(0),
          child: const SizedBox(width: 3, height: double.infinity),
        ),
      ),
    ),
  );
}

void _dispose(GerakNode node) => node.dispose();
