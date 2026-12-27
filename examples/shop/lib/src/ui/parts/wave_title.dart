import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show GerakNode, fadeColour;

import '../../motion/page_turn.dart';
import '../type.dart';

/// A toy's name whose letters turn from gray to black one after another as its page comes to the
/// middle, and back to gray as it leaves (see [inkedLetters]).
///
/// The words change only when a letter does, not in every frame of a swipe.
class WaveTitle extends StatefulWidget {
  final String text;

  /// The node whose pose tells, as `away`, how far the page is from the middle.
  final GerakNode headline;

  /// The page's own node. The name fades in with it, but not by its `beside`: the gray letters
  /// are what shows that a page is at the side.
  final GerakNode page;

  /// The colour of a black letter.
  final Color colour;

  const WaveTitle(
    this.text, {
    super.key,
    required this.headline,
    required this.page,
    required this.colour,
  });

  @override
  State<WaveTitle> createState() => WaveTitleState();
}

class WaveTitleState extends State<WaveTitle> {
  late List<String> _letters = widget.text.characters.toList();
  late ({int from, int to}) _inked = _inkedNow;
  late double _opacity = widget.page.opacity;

  /// The letters that are black now, from the first up to but not including the last.
  ({int from, int to}) get inked => _inked;

  ({int from, int to}) get _inkedNow =>
      inkedLetters(_letters.length, widget.headline.pose['away'] ?? 0);

  @override
  void initState() {
    super.initState();
    _listen(widget);
  }

  @override
  void didUpdateWidget(WaveTitle oldWidget) {
    super.didUpdateWidget(oldWidget);
    _unlisten(oldWidget);
    _listen(widget);
    _letters = widget.text.characters.toList();
    _inked = _inkedNow;
    _opacity = widget.page.opacity;
  }

  @override
  void dispose() {
    _unlisten(widget);
    super.dispose();
  }

  void _listen(WaveTitle title) {
    title.headline.addListener(_follow);
    title.page.addListener(_follow);
  }

  void _unlisten(WaveTitle title) {
    title.headline.removeListener(_follow);
    title.page.removeListener(_follow);
  }

  void _follow() {
    final inked = _inkedNow;
    final opacity = widget.page.opacity;
    if (inked == _inked && opacity == _opacity) return;
    setState(() {
      _inked = inked;
      _opacity = opacity;
    });
  }

  @override
  Widget build(BuildContext context) {
    final black = fadeColour(widget.colour, _opacity);
    final gray = fadeColour(black, grayLetterOpacity);
    return Text.rich(
      TextSpan(
        children: [
          // A span for every letter, always, so a change is one of colours alone.
          for (final (i, letter) in _letters.indexed)
            TextSpan(
              text: letter,
              style: TextStyle(
                color: i >= _inked.from && i < _inked.to ? black : gray,
              ),
            ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: cardNameStyle(black),
    );
  }
}
