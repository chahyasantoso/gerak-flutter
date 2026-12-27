import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:gerak_flutter/gerak_flutter.dart' show GerakNode;

import '../../motion/page_turn.dart';
import '../letter_sheet.dart';

/// A toy's name whose letters grow bolder one after another as its page comes to the middle, and
/// lighter as it leaves, by the `away` of [headline]'s pose (see [letterBoldness]).
///
/// At rest it is [child], the name as plain text, which also gives it its size and is what screen
/// readers read. While its letters change or it is faint it is drawn from [sheet] instead, so the
/// text is never laid out again.
class WaveTitle extends SingleChildRenderObjectWidget {
  final String text;
  final GerakNode headline;
  final LetterSheet sheet;
  final Color colour;
  final double opacity;

  const WaveTitle(
    this.text, {
    super.key,
    required this.headline,
    required this.sheet,
    required this.colour,
    this.opacity = 1,
    required Text super.child,
  });

  @override
  RenderWaveTitle createRenderObject(BuildContext context) =>
      RenderWaveTitle(text, headline, sheet, colour, opacity);

  @override
  void updateRenderObject(BuildContext context, RenderWaveTitle renderObject) =>
      renderObject
        ..text = text
        ..headline = headline
        ..sheet = sheet
        ..colour = colour
        ..opacity = opacity;
}

/// Draws a [WaveTitle].
class RenderWaveTitle extends RenderProxyBox {
  String _text;
  GerakNode _headline;
  LetterSheet _sheet;
  Color _colour;
  double _opacity;
  late double _away = _awayNow;

  RenderWaveTitle(
    this._text,
    this._headline,
    this._sheet,
    this._colour,
    this._opacity,
  );

  set text(String value) {
    if (value == _text) return;
    _text = value;
    markNeedsPaint();
  }

  set headline(GerakNode value) {
    if (identical(value, _headline)) return;
    if (attached) _headline.removeListener(_follow);
    _headline = value;
    if (attached) _headline.addListener(_follow);
    _follow();
  }

  set sheet(LetterSheet value) {
    if (identical(value, _sheet)) return;
    _sheet = value;
    markNeedsPaint();
  }

  set colour(Color value) {
    if (value == _colour) return;
    _colour = value;
    markNeedsPaint();
  }

  set opacity(double value) {
    if (value == _opacity) return;
    _opacity = value;
    markNeedsPaint();
  }

  double get _awayNow => _headline.pose['away'] ?? 0;

  void _follow() {
    final next = _awayNow;
    if (next == _away) return;
    _away = next;
    markNeedsPaint();
  }

  /// Whether the name shows as its plain text now.
  bool get resting {
    if (_opacity < 1) return false;
    final count = _text.characters.length;
    // The first and the last letter are the first and the last to change.
    return letterBoldness(0, count, _away) == 1 &&
        letterBoldness(count - 1, count, _away) == 1;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _headline.addListener(_follow);
    _follow();
  }

  @override
  void detach() {
    _headline.removeListener(_follow);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_opacity <= 0) return;
    if (resting) {
      super.paint(context, offset);
      return;
    }
    _sheet.paint(
      context.canvas,
      offset,
      _text,
      colour: _colour.withValues(alpha: _colour.a * _opacity),
      maxWidth: size.width,
      boldness: (index, count) => letterBoldness(index, count, _away),
    );
  }
}
