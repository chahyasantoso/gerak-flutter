import 'package:flutter/widgets.dart';

import 'widget.dart';

/// What [splitText] cuts text into: letters (grapheme clusters, so an emoji or an accented letter
/// stays whole) or words.
enum SplitTextBy { letters, words }

/// One letter or word of a [TextSplit]: its text, where it sits in [TextSplit.text], and the node
/// the engine moves it with.
final class TextPiece {
  /// The piece's text: one letter (a grapheme) or one word.
  final String text;

  /// Where the piece sits in [TextSplit.text].
  final TextRange range;

  /// The node that moves the piece.
  final GerakNode node;

  const TextPiece({
    required this.text,
    required this.range,
    required this.node,
  });
}

/// Text cut into pieces for [SplitText] to lay out. Give each piece's node to `engine.element`, and
/// [dispose] the split when its widget is gone.
final class TextSplit {
  /// The text as laid out: runs of white space made one space, and the ends trimmed.
  final String text;

  /// The letters or words in reading order. Spaces are not pieces.
  final List<TextPiece> pieces;

  const TextSplit._(this.text, this.pieces);

  /// Every piece's node, in reading order: handy for `stagger`.
  List<GerakNode> get nodes => [for (final piece in pieces) piece.node];

  /// Disposes every piece's node. Remove their elements from the engine first.
  void dispose() {
    for (final piece in pieces) {
      piece.node.dispose();
    }
  }
}

final _whiteSpace = RegExp(r'\s+');

/// Cuts [text] into letters or words, each with its own [GerakNode] named `'$name i'`.
/// Runs of white space become one space and the ends are trimmed, as in gerak's DOM `splitText`.
/// [onRemoved] is each node's, as in [GerakNode]: `(node) => node.dispose()` lets each node go
/// once the engine takes its element out, instead of [TextSplit.dispose].
TextSplit splitText(
  String text, {
  SplitTextBy by = SplitTextBy.letters,
  String name = 'piece',
  void Function(GerakNode node)? onRemoved,
}) {
  final normal = text.replaceAll(_whiteSpace, ' ').trim();
  final pieces = <TextPiece>[];
  void add(String piece, int start) => pieces.add(
    TextPiece(
      text: piece,
      range: TextRange(start: start, end: start + piece.length),
      node: GerakNode(name: '$name ${pieces.length}', onRemoved: onRemoved),
    ),
  );

  var start = 0;
  for (final word in normal.isEmpty ? const <String>[] : normal.split(' ')) {
    switch (by) {
      case SplitTextBy.words:
        add(word, start);
      case SplitTextBy.letters:
        var at = start;
        for (final letter in word.characters) {
          add(letter, at);
          at += letter.length;
        }
    }
    start += word.length + 1;
  }
  return TextSplit._(normal, List.unmodifiable(pieces));
}

/// Lays out [split]'s whole text once, as a [Text] would, then draws each piece as its own [Moved]
/// at the box that layout gave it, so kerning and line breaks stay those of the full text.
/// Screen readers get the whole text as one label; the pieces are hidden from them.
class SplitText extends StatelessWidget {
  /// The pieces to lay out and move.
  final TextSplit split;

  /// The text style, as in [Text].
  final TextStyle? style;

  /// How lines are aligned, as in [Text].
  final TextAlign textAlign;

  /// The most lines to lay out, or null for no limit.
  final int? maxLines;

  /// Where each piece turns and scales about, within its own box.
  final AlignmentGeometry pieceAlignment;

  const SplitText(
    this.split, {
    super.key,
    this.style,
    this.textAlign = TextAlign.start,
    this.maxLines,
    this.pieceAlignment = Alignment.center,
  });

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(this.style);
    final direction = Directionality.of(context);
    final scaler =
        MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    return Semantics(
      label: split.text,
      textDirection: direction,
      container: true,
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final layout =
                TextPainter(
                  text: TextSpan(text: split.text, style: style),
                  textAlign: textAlign,
                  textDirection: direction,
                  textScaler: scaler,
                  maxLines: maxLines,
                )..layout(
                  minWidth: constraints.minWidth,
                  maxWidth: constraints.maxWidth,
                );
            final size = constraints.constrain(layout.size);
            final lines = layout.computeLineMetrics();
            final spots = [
              for (final piece in split.pieces)
                spotOf(layout, lines, piece.range),
            ];
            layout.dispose();
            return SizedBox.fromSize(
              size: size,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final (i, piece) in split.pieces.indexed)
                    if (spots[i] case (
                      :final left,
                      :final width,
                      :final baseline,
                    ))
                      Positioned(
                        key: ObjectKey(piece.node),
                        left: left,
                        top: 0,
                        width: width,
                        // Each piece sits on its line's baseline, so mixed sizes and line heights
                        // line up as in the full text.
                        child: Baseline(
                          baseline: baseline,
                          baselineType: TextBaseline.alphabetic,
                          child: Moved(
                            node: piece.node,
                            alignment: pieceAlignment,
                            child: Text(
                              piece.text,
                              style: style,
                              textDirection: direction,
                              textScaler: scaler,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.visible,
                            ),
                          ),
                        ),
                      ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Where [range] sits in [layout]: its left edge and width, and its line's baseline; null when
  /// [maxLines] cut it off. A word too long for one line breaks across lines; it is then placed on
  /// its first line.
  @visibleForTesting
  static ({double left, double width, double baseline})? spotOf(
    TextPainter layout,
    List<LineMetrics> lines,
    TextRange range,
  ) {
    final boxes = layout.getBoxesForSelection(
      TextSelection(baseOffset: range.start, extentOffset: range.end),
    );
    if (boxes.isEmpty || lines.isEmpty) return null;
    final first = boxes.first;
    var box = first.toRect();
    for (final other in boxes.skip(1)) {
      if (other.top != first.top) break;
      box = box.expandToInclude(other.toRect());
    }
    final middle = box.center.dy;
    final line = lines.reduce(
      (a, b) =>
          (a.baseline - middle).abs() <= (b.baseline - middle).abs() ? a : b,
    );
    return (left: box.left, width: box.width, baseline: line.baseline);
  }
}
